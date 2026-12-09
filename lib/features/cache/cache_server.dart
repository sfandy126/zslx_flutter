import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/utils/utils.dart';

import '../../services/bjy_server.dart';
import 'cache_data.dart';
import 'download_network_policy.dart';
import '../../widgets/dialog.dart';

/// 全局下载状态；页面退出后任务继续，完成信息持久保存。
class CacheServer extends ChangeNotifier {
  CacheServer._({this._queryTasks, this._pauseTask, this._networkPolicy});
  @visibleForTesting
  factory CacheServer.forTesting({
    required Future<List<Task>> Function(String) queryTasks,
    required Future<bool> Function(Task) pauseTask,
    DownloadNetworkPolicy? networkPolicy,
  }) => CacheServer._(
    queryTasks: queryTasks,
    pauseTask: pauseTask,
    networkPolicy: networkPolicy,
  );
  final Future<List<Task>> Function(String)? _queryTasks;
  final Future<bool> Function(Task)? _pauseTask;
  final DownloadNetworkPolicy? _networkPolicy;
  DownloadNetworkPolicy get networkPolicy =>
      _networkPolicy ?? DownloadNetworkPolicy.instance;
  static final instance = CacheServer._();
  static const _maxConcurrentDownloads = 3;
  Future<void>? _downloadQueueConfiguration;
  _CacheAccount _account = _CacheAccount(null);
  final Map<String, _CacheAccount> _accounts = {};
  final Map<String, Completer<TaskStatusUpdate>> _taskResults = {};
  final Map<String, Completer<bool>> _nativePauses = {};
  final Set<String> _restartNativeTasks = {};
  Future<void> _downloadChanges = Future.value();
  int _nextTaskAttempt = 0;
  bool _switching = false;
  String? get userId => _account.userId;
  String get _storageKey =>
      'course_video_caches_v2_${Uri.encodeComponent(userId ?? "anonymous")}';
  String _folderName(String id) =>
      '${Uri.encodeComponent(userId ?? "anonymous")}/${Uri.encodeComponent(id)}';

  Future<void> bindUser(String? id) {
    final normalized = id == null || id.isEmpty || id == '0' ? null : id;
    return _changeDownloads(() async {
      if (userId == normalized) return;
      _switching = true;
      try {
        if (_initialization != null) await _initialization;
        await _pauseAll();
        _account = _accounts.putIfAbsent(
          normalized ?? '',
          () => _CacheAccount(normalized),
        );
        notifyListeners();
        await initialize();
      } finally {
        _switching = false;
      }
    });
  }

  Future<T> _changeDownloads<T>(Future<T> Function() change) {
    final next = _downloadChanges.then((_) => change());
    _downloadChanges = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  Future<void> pauseAll() => _changeDownloads(_pauseAll);

  Future<void> _pauseAll() async {
    final account = _account;
    account.suspended = true;
    for (final id in account.waitingDownloads) {
      account._states[id] = CacheState.paused;
    }
    account.waitingDownloads.clear();
    for (final id in account._runs.keys.toList()) {
      if (account._states[id] != CacheState.downloading) continue;
      try {
        await _pause(id);
      } catch (_) {
        final task = account._tasks[id];
        if (task != null) await FileDownloader().cancelTaskWithId(task.taskId);
        account._runs.remove(id);
      }
      if (account._states[id] != CacheState.completed) {
        account._states[id] = CacheState.paused;
      }
      account.activeDownloads.remove(id);
    }
    for (final data in account._records.values.toList()) {
      if (data.cacheType == CacheType.playback &&
          data.bjyIdentifier != null &&
          account._states[data.prid] != CacheState.completed) {
        BjyServer.pausePlaybackDownload(data.bjyIdentifier!);
        BjyServer.detachPlaybackDownload(data.bjyIdentifier!);
        account._states[data.prid] = CacheState.paused;
      }
    }
    // 同时处理应用重启后仍由系统维护的后台队列。
    if (userId != null && account._initialized) {
      try {
        final group = 'course_cache_${Uri.encodeComponent(userId!)}';
        final tasks =
            await (_queryTasks?.call(group) ??
                FileDownloader().allTasks(group: group));
        for (final task in tasks) {
          String? id;
          if (task.metaData.isNotEmpty) {
            final meta = jsonDecode(task.metaData) as Map;
            if (meta['user_id'] == userId) id = meta['prid']?.toString();
          }
          if (id != null && account._states[id] == CacheState.paused) continue;
          if (!await (_pauseTask?.call(task) ?? FileDownloader().pause(task))) {
            await FileDownloader().cancelTaskWithId(task.taskId);
          }
          if (id != null &&
              account._records.containsKey(id) &&
              account._states[id] != CacheState.completed) {
            account._states[id] = CacheState.paused;
          }
        }
      } catch (error) {
        Utils.log('Cache native queue pause: $error');
      }
    }
    if (account._initialized) await _save();
    notifyListeners();
  }

  Future<void> _waitUntilResumed(String id, Object run) async {
    final account = _account;
    _checkRun(id, run);
    while (account.suspended || _isWaitingToStart(id)) {
      final gate = account.gates.putIfAbsent(id, () => Completer<void>());
      await gate.future;
      _checkRun(id, run);
    }
    _checkRun(id, run);
  }

  bool _isWaitingToStart(String id) =>
      state(id) == CacheState.waiting || state(id) == CacheState.paused;

  Map<String, CacheState> get _states => _account._states;
  Map<String, CacheData> get _records => _account._records;
  Set<String> get _completed => _account._completed;
  Map<String, double> get progress => _account.progress;
  Map<String, int> get downloadedBytes => _account.downloadedBytes;
  Map<String, int> get totalBytes => _account.totalBytes;
  Map<String, DownloadTask> get _tasks => _account._tasks;
  Map<String, Object> get _runs => _account._runs;
  Set<String> get _hls => _account._hls;
  Map<String, int> get _finishedBytes => _account._finishedBytes;
  Map<String, int> get _resourceCount => _account._resourceCount;
  Map<String, int> get _finishedCount => _account._finishedCount;
  DateTime? get _lastProgressWrite => _account._lastProgressWrite;
  set _lastProgressWrite(DateTime? value) =>
      _account._lastProgressWrite = value;

  void _persistProgress() {
    final now = DateTime.now();
    if (_lastProgressWrite != null &&
        now.difference(_lastProgressWrite!).inSeconds < 3) {
      return;
    }
    _lastProgressWrite = now;
    unawaited(
      _save().catchError((Object error) {
        Utils.log("Cache progress save failed: $error");
      }),
    );
  }

  List<CacheData> records(CacheType type, {bool? completed}) => _records.values
      .where(
        (data) =>
            data.cacheType == type &&
            (completed == null ||
                (state(data.prid) == CacheState.completed) == completed),
      )
      .toList()
      .reversed
      .toList();

  void _checkRun(String id, Object run) {
    if (_runs[id] != run) throw StateError('任务已删除');
  }

  Future<void> pause(String id) {
    final owner = _account;
    return _changeDownloads(() async {
      if (!identical(owner, _account)) return;
      if (owner.waitingDownloads.remove(id)) {
        _states[id] = CacheState.paused;
        notifyListeners();
      } else {
        await _pause(id);
      }
      await _fillDownloadSlots();
      await _save(owner);
    });
  }

  Future<void> _pause(String id, {bool requeue = false}) async {
    final owner = _account;
    final data = _records[id];
    if (data == null || state(id) != CacheState.downloading) return;
    final task = _tasks[id];
    if (data.cacheType == CacheType.playback) {
      final room = data.bjyIdentifier;
      if (room != null && owner.startedPlaybacks.contains(id)) {
        BjyServer.pausePlaybackDownload(room);
      }
    } else if (task != null && !await _pauseNativeTask(task)) {
      final downloader = FileDownloader();
      if (_taskResults.containsKey(task.taskId) &&
          !await downloader.cancelTaskWithId(task.taskId) &&
          _taskResults.containsKey(task.taskId)) {
        throw StateError('当前任务暂不支持暂停');
      }
      _restartNativeTasks.add(task.taskId);
      _tasks.remove(id);
      _finishNativeTask(task, TaskStatusUpdate(task, TaskStatus.canceled));
    }
    if (state(id) != CacheState.downloading) return;
    _states[id] = requeue ? CacheState.waiting : CacheState.paused;
    owner.activeDownloads.remove(id);
    if (requeue) owner.waitingDownloads.add(id);
    notifyListeners();
    await _save(owner);
  }

  Future<void> _makeDownloadSlot() async {
    final activeDownloads = _account.activeDownloads;
    if (activeDownloads.length >= _maxConcurrentDownloads) {
      final oldest = activeDownloads.first;
      await _pause(oldest, requeue: true);
    }
  }

  void _activateDownload(String id) {
    _account.suspended = false;
    _account.activeDownloads.add(id);
    _states[id] = CacheState.downloading;
  }

  Future<void> _fillDownloadSlots() async {
    final owner = _account;
    while (!owner.suspended &&
        owner.activeDownloads.length < _maxConcurrentDownloads &&
        owner.waitingDownloads.isNotEmpty) {
      final id = owner.waitingDownloads.first;
      owner.waitingDownloads.remove(id);
      try {
        if (!await networkPolicy.mayDownload()) {
          owner._states[id] = CacheState.paused;
          notifyListeners();
          await _save(owner);
          continue;
        }
        await _resumeRun(id);
      } catch (error) {
        if (_states[id] == CacheState.waiting) {
          _states[id] = CacheState.paused;
          notifyListeners();
        }
        Utils.log('Cache queue resume: $error');
      }
    }
  }

  Future<void> _resumeRun(String id) async {
    final owner = _account;
    final data = _records[id]!;
    if (data.cacheType == CacheType.playback) {
      if (data.bjyIdentifier != null && owner.startedPlaybacks.contains(id)) {
        BjyServer.resumePlaybackDownload(data.bjyIdentifier!);
      }
    } else if (_tasks[id] != null &&
        !owner.gates.containsKey(id) &&
        !await FileDownloader().resume(_tasks[id]!)) {
      throw StateError('恢复失败，请稍后重试');
    }
    if (!_isWaitingToStart(id)) return;
    owner.waitingDownloads.remove(id);
    _activateDownload(id);
    owner.gates.remove(id)?.complete();
    notifyListeners();
  }

  Future<void> resume(String id, {BuildContext? context}) async {
    final owner = _account;
    if (!await networkPolicy.mayDownload(
      confirm: context == null
          ? null
          : () async {
              if (!context.mounted) return false;
              return MDDialog.show(
                context,
                content: '当前为蜂窝网络，下载可能会消耗一定流量，是否继续下载。',
                buttons: const ['取消', '继续'],
              );
            },
    )) {
      return;
    }
    if (!identical(owner, _account)) return;
    final restart = await _changeDownloads(() async {
      if (!identical(owner, _account) || _switching || userId == null) {
        throw StateError('请先登录');
      }
      final data = _records[id];
      if (data == null || !_isWaitingToStart(id) || !_runs.containsKey(id)) {
        return data;
      }
      await _makeDownloadSlot();
      try {
        if (_isWaitingToStart(id)) await _resumeRun(id);
      } finally {
        await _fillDownloadSlots();
        await _save(owner);
      }
      return null;
    });
    if (restart == null) return;
    await _download(
      restart,
      prioritize: true,
      playbackParams: restart.cacheType == CacheType.playback
          ? {
              'type': restart.type,
              'section_id': restart.id,
              'get_hf_data_check': restart.historyCheck ?? '',
            }
          : null,
    );
  }

  Future<void> delete(String id) {
    final owner = _account;
    return _changeDownloads(() async {
      if (!identical(owner, _account)) throw StateError('账号已切换');
      await _delete(id);
    });
  }

  Future<void> _delete(String id) async {
    if (_switching || userId == null) throw StateError('请先登录');
    final owner = _account;
    final folderName = _folderName(id);
    final data = _records[id];
    if (data == null) return;
    owner._runs.remove(id);
    owner.startedPlaybacks.remove(id);
    final task = owner._tasks.remove(id);
    final gate = owner.gates.remove(id);
    if (gate != null && !gate.isCompleted) gate.complete();
    if (task != null) {
      await FileDownloader().cancelTaskWithId(task.taskId);
      final completion = _taskResults.remove(task.taskId);
      if (completion != null && !completion.isCompleted) {
        completion.complete(TaskStatusUpdate(task, TaskStatus.canceled));
      }
    }
    if (data.cacheType == CacheType.playback && data.bjyIdentifier != null) {
      var shared = _accounts.values
          .expand((account) => account._records.values)
          .any(
            (other) =>
                (other.prid != id || other.userId != owner.userId) &&
                other.bjyIdentifier == data.bjyIdentifier,
          );
      if (!shared) {
        final prefs = await SharedPreferences.getInstance();
        for (final key in prefs.getKeys().where(
          (key) => key.startsWith('course_video_caches_v2_'),
        )) {
          final raw = prefs.getString(key);
          if (raw == null) continue;
          final entries = (jsonDecode(raw) as Map).values;
          if (entries.any(
            (entry) =>
                entry is Map &&
                entry['data'] is Map &&
                entry['data']['user_id'] != owner.userId &&
                entry['data']['bjyIdentifier'] == data.bjyIdentifier,
          )) {
            shared = true;
            break;
          }
        }
      }
      if (!shared) BjyServer.deletePlaybackDownload(data.bjyIdentifier!);
    } else if (data.cacheType == CacheType.video) {
      final support = await getApplicationSupportDirectory();
      final folder = Directory('${support.path}/course_cache/$folderName');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
    owner._records.remove(id);
    owner._states.remove(id);
    owner.activeDownloads.remove(id);
    owner.waitingDownloads.remove(id);
    owner._completed.remove(id);
    owner.progress.remove(id);
    owner.downloadedBytes.remove(id);
    owner.totalBytes.remove(id);
    await _fillDownloadSlots();
    await _save(owner);
    notifyListeners();
  }

  /// 课程入口提供权威的所属课程信息，同时保持旧任务标识与本地文件路径。
  Future<void> updateCourseMetadata(List<CacheData> items) async {
    var changed = false;
    for (final data in items) {
      final existing = _records[data.prid];
      if (existing == null ||
          existing.userId != userId ||
          data.userId != userId) {
        continue;
      }
      _records[data.prid] = data.copyWith(
        userId: existing.userId,
        url: existing.url,
        localPath: existing.localPath,
        bjyIdentifier: existing.bjyIdentifier,
      );
      changed = true;
    }
    if (changed) {
      await _save();
      notifyListeners();
    }
  }

  /// 只有课程 ID 和课程类型同时相同才归为同一课程。
  Map<String, List<CacheData>> completedCourses(CacheType type) {
    final courses = <String, Map<String, CacheData>>{};
    for (final data in records(type, completed: true)) {
      courses.putIfAbsent(data.courseKey, () => {})[data.prid] = data;
    }
    final result = courses.map(
      (key, videos) => MapEntry(key, videos.values.toList()),
    );
    return result;
  }

  List<CacheData> completedCourse(
    CacheType type,
    String courseId,
    String courseType,
  ) => completedCourses(type)['${courseType.trim()}|${courseId.trim()}'] ?? [];

  Future<void> deleteCourse(CacheData course) async {
    if (course.userId != userId) throw StateError('缓存不属于当前账号');
    final items = completedCourse(
      course.cacheType,
      course.courseId ?? '',
      course.courseType ?? '',
    );
    for (final data in items) {
      if (course.userId != userId) throw StateError('账号已切换');
      await delete(data.prid);
    }
  }

  Future<void>? get _initialization => _account._initialization;
  set _initialization(Future<void>? value) => _account._initialization = value;
  bool get _initialized => _account._initialized;
  set _initialized(bool value) => _account._initialized = value;
  bool get initialized => _initialized;
  Future<void> _writes = Future.value();

  CacheState state(String id) => _states[id] ?? CacheState.ready;
  CacheData? record(String id) => _records[id];

  void markFailed(String id) {
    _states[id] = CacheState.failed;
    _account.activeDownloads.remove(id);
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await (_initialization ??= _load());
      _initialized = true;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _load() async {
    final owner = _account;
    FileDownloader().registerCallbacks(
      group: 'course_cache_${Uri.encodeComponent(userId ?? 'anonymous')}',
      taskStatusCallback: (update) {
        if (update.status == TaskStatus.paused || update.status.isFinalState) {
          _nativePauses
              .remove(update.task.taskId)
              ?.complete(update.status == TaskStatus.paused);
        }
        if (update.status.isFinalState) {
          owner._tasks.removeWhere(
            (_, task) => task.taskId == update.task.taskId,
          );
          _finishNativeTask(update.task, update);
        }
      },
      taskProgressCallback: (update) {
        for (final entry in _tasks.entries) {
          if (entry.value.taskId != update.task.taskId ||
              !_runs.containsKey(entry.key)) {
            continue;
          }
          final expected = update.expectedFileSize;
          if (expected > 0 && update.progress >= 0) {
            final id = entry.key;
            downloadedBytes[id] =
                (_finishedBytes[id] ?? 0) +
                (expected * update.progress).round();
            if (!_hls.contains(id)) {
              totalBytes[id] = expected;
              progress[id] = update.progress;
            } else {
              progress[id] =
                  ((_finishedCount[id] ?? 0) + update.progress) /
                  (_resourceCount[id] ?? 1);
            }
            _persistProgress();
            notifyListeners();
          }
        }
      },
    );
    final prefs = await SharedPreferences.getInstance();
    if (userId == null) return;
    final raw = prefs.getString(_storageKey);
    if (raw == null) return;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    for (final entry in data.entries) {
      final json = Map<String, dynamic>.from(entry.value as Map);
      final CacheData record;
      if (json['data'] is Map) {
        record = CacheData.fromJson(
          Map<String, dynamic>.from(json['data'] as Map),
        );
      } else {
        // 兼容旧版仅保存 room/path 的缓存记录，沿用原唯一值。
        final parts = entry.key.split('_');
        record = CacheData(
          cacheType: json['room'] != null
              ? CacheType.playback
              : CacheType.video,
          courseType: parts.first,
          courseId: parts.length > 2
              ? parts.sublist(1, parts.length - 1).join('_')
              : '',
          id: parts.last,
          type: parts.first,
          name: '',
          bjyIdentifier: json['room'] as String?,
          localPath: json['path'] as String?,
        );
      }
      if (record.userId != userId) continue;
      _records[entry.key] = record;
      downloadedBytes[entry.key] =
          (json['downloadedBytes'] as num?)?.toInt() ?? 0;
      totalBytes[entry.key] = (json['totalBytes'] as num?)?.toInt() ?? 0;
      if (totalBytes[entry.key]! > 0) {
        progress[entry.key] =
            downloadedBytes[entry.key]! / totalBytes[entry.key]!;
      }
      final exists =
          record.bjyIdentifier?.isNotEmpty == true ||
          (record.localPath != null && await File(record.localPath!).exists());
      final complete = json['complete'] == true && exists;
      if (complete) _completed.add(entry.key);
      _states[entry.key] = complete
          ? CacheState.completed
          : json['state'] == 'paused' || json['state'] == 'waiting'
          ? CacheState.paused
          : CacheState.failed;
    }
    notifyListeners();
  }

  Future<void> _save([_CacheAccount? account]) {
    final owner = account ?? _account;
    final key =
        'course_video_caches_v2_${Uri.encodeComponent(owner.userId ?? "anonymous")}';
    final snapshot = jsonEncode(
      owner._records.map(
        (id, data) => MapEntry(id, {
          'data': data.toJson(),
          'complete': owner._completed.contains(id),
          'state': (owner._states[id] ?? CacheState.ready).name,
          'downloadedBytes': owner.downloadedBytes[id] ?? 0,
          'totalBytes': owner.totalBytes[id] ?? 0,
        }),
      ),
    );
    _writes = _writes.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, snapshot);
    });
    return _writes;
  }

  Future<void> download(
    CacheData data, {
    Map<String, dynamic>? playbackParams,
  }) => _download(data, playbackParams: playbackParams);

  Future<void> _download(
    CacheData data, {
    Map<String, dynamic>? playbackParams,
    bool prioritize = false,
  }) async {
    final account = _account;
    final id = data.prid;
    final url = data.url;
    final run = await _changeDownloads(() async {
      if (!identical(account, _account) || _switching || userId == null) {
        throw StateError('请先登录');
      }
      await initialize();
      if (data.userId != null && data.userId != userId) {
        throw StateError('下载不属于当前账号');
      }
      if (state(id) == CacheState.completed || _runs.containsKey(id)) {
        return null;
      }
      if (data.cacheType == CacheType.playback && playbackParams == null) {
        throw StateError('回放参数为空');
      }
      if (data.cacheType == CacheType.video && (url == null || url.isEmpty)) {
        throw StateError('视频地址为空');
      }
      if (!await networkPolicy.mayDownload()) {
        if (!identical(account, _account)) return null;
        _records[id] = data.copyWith(userId: userId);
        _states[id] = CacheState.paused;
        progress.putIfAbsent(id, () => 0);
        notifyListeners();
        await _save(account);
        return null;
      }
      if (prioritize) await _makeDownloadSlot();
      final run = Object();
      _runs[id] = run;
      account.suspended = false;
      progress[id] = 0;
      data = data.copyWith(userId: userId);
      _records.remove(id);
      _records[id] = data;
      downloadedBytes[id] = 0;
      totalBytes[id] = 0;
      _finishedBytes[id] = 0;
      _finishedCount[id] = 0;
      _resourceCount[id] = 1;
      if (data.url?.split('?').first.endsWith('.m3u8') == true) _hls.add(id);
      _completed.remove(id);
      if (prioritize) {
        _activateDownload(id);
      } else {
        _states[id] = CacheState.waiting;
        account.waitingDownloads.add(id);
        await _fillDownloadSlots();
      }
      notifyListeners();
      return run;
    });
    if (run == null) return;
    try {
      await _save(account);
      await _waitUntilResumed(id, run);
      if (data.cacheType == CacheType.playback) {
        if (playbackParams == null) throw StateError('回放参数为空');
        final room = await BjyServer.downloadPlayback(
          params: playbackParams,
          onReady: (room) async {
            _checkRun(id, run);
            await _waitUntilResumed(id, run);
            _records[id] = data.copyWith(bjyIdentifier: room);
            account.startedPlaybacks.add(id);
          },
          onBytes: (downloaded, total) {
            if (_runs[id] != run) return;
            downloadedBytes[id] = downloaded;
            totalBytes[id] = total;
            _persistProgress();
          },
          onProgress: (value) {
            if (_runs[id] != run) return;
            progress[id] = value;
            notifyListeners();
          },
        );
        _checkRun(id, run);
        _records[id] = data.copyWith(bjyIdentifier: room);
      } else {
        if (url == null || url.isEmpty) throw StateError('视频地址为空');
        final folderName = _folderName(id);
        final directory = await getApplicationSupportDirectory();
        _checkRun(id, run);
        final folder = Directory('${directory.path}/course_cache/$folderName');
        await folder.create(recursive: true);
        final path = await _downloadResource(
          Uri.parse(url),
          folder,
          'video',
          id,
          run,
        );
        _checkRun(id, run);
        _records[id] = data.copyWith(localPath: path);
      }
      _checkRun(id, run);
      progress[id] = 1;
      _completed.add(id);
      _states[id] = CacheState.completed;
      account.activeDownloads.remove(id);
    } catch (_) {
      if (account._runs[id] == run &&
          account._states[id] != CacheState.completed) {
        account.activeDownloads.remove(id);
        account._states[id] = account.suspended
            ? CacheState.paused
            : CacheState.failed;
      }
    } finally {
      if (account._runs[id] == run) {
        account._runs.remove(id);
        account._tasks.remove(id);
        account._hls.remove(id);
        account.startedPlaybacks.remove(id);
        account.waitingDownloads.remove(id);
        notifyListeners();
        await _changeDownloads(() async {
          if (identical(account, _account)) await _fillDownloadSlots();
          await _save(account);
        });
      }
    }
  }

  void _finishNativeTask(Task task, TaskStatusUpdate update) {
    _taskResults.remove(task.taskId)?.complete(update);
  }

  Future<bool> _pauseNativeTask(DownloadTask task) async {
    final paused = Completer<bool>();
    _nativePauses[task.taskId] = paused;
    try {
      if (!await FileDownloader().pause(task)) return false;
      // Android 先接受暂停请求，停止下载后才发送状态更新。
      return await paused.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => false,
      );
    } finally {
      _nativePauses.remove(task.taskId);
    }
  }

  Future<void> _configureDownloadQueue() async {
    try {
      final results = await FileDownloader().configure(
        globalConfig: (
          Config.holdingQueue,
          (_maxConcurrentDownloads, null, null),
        ),
      );
      for (final (setting, message) in results) {
        if (message.isNotEmpty) throw StateError('$setting: $message');
      }
    } catch (_) {
      _downloadQueueConfiguration = null;
      rethrow;
    }
  }

  /// HLS 清单中的片段、密钥和子清单一并保存，确保断网可播放。
  Future<String> _downloadResource(
    Uri uri,
    Directory folder,
    String name,
    String id,
    Object run, [
    int depth = 0,
  ]) async {
    await (_downloadQueueConfiguration ??= _configureDownloadQueue());
    if (depth > 6) throw StateError('视频清单层级无效');
    final playlist = uri.path.toLowerCase().endsWith('.m3u8');
    final extension = uri.path.split('/').last.split('.').last;
    final safeExtension = RegExp(r'^[a-zA-Z0-9]{1,5}$').hasMatch(extension)
        ? extension
        : 'mp4';
    final filename = '$name.${playlist ? 'm3u8' : safeExtension}';
    while (true) {
      await _waitUntilResumed(id, run);
      final completion = Completer<TaskStatusUpdate>();
      final task = await _changeDownloads(() async {
        _checkRun(id, run);
        if (_isWaitingToStart(id) || _account.suspended) return null;
        final task = DownloadTask(
          url: uri.toString(),
          taskId:
              '${Uri.encodeComponent(userId!)}_${id}_${identityHashCode(run)}_${_nextTaskAttempt++}_$name',
          group: 'course_cache_${Uri.encodeComponent(userId!)}',
          filename: filename,
          metaData: jsonEncode({'user_id': userId, 'prid': id}),
          directory: folder.path,
          baseDirectory: BaseDirectory.root,
          updates: Updates.statusAndProgress,
          allowPause: true,
          retries: 3,
        );
        _tasks[id] = task;
        _taskResults[task.taskId] = completion;
        try {
          if (!await FileDownloader().enqueue(task)) {
            throw StateError('无法创建下载任务');
          }
        } catch (_) {
          _taskResults.remove(task.taskId);
          _tasks.remove(id);
          rethrow;
        }
        return task;
      });
      if (task == null) continue;
      final result = await completion.future;
      final restart = await _changeDownloads(() async {
        final restart = _restartNativeTasks.remove(task.taskId);
        _checkRun(id, run);
        return restart;
      });
      if (result.status == TaskStatus.complete) break;
      if (!restart) throw StateError('下载失败');
    }
    final file = File('${folder.path}/$filename');
    final bytes = await file.length();
    _finishedBytes[id] = (_finishedBytes[id] ?? 0) + bytes;
    downloadedBytes[id] = _finishedBytes[id]!;
    _finishedCount[id] = (_finishedCount[id] ?? 0) + 1;
    if (playlist) {
      final lines = await file.readAsLines();
      final references = lines.fold<int>(
        0,
        (count, line) =>
            count +
            (line.trim().isNotEmpty && !line.startsWith('#')
                ? 1
                : RegExp('URI="([^"]+)"').allMatches(line).length),
      );
      _resourceCount[id] = (_resourceCount[id] ?? 1) + references;
      var index = 0;
      final output = <String>[];
      for (final line in lines) {
        var updated = line;
        if (line.trim().isNotEmpty && !line.startsWith('#')) {
          final local = await _downloadResource(
            uri.resolve(line.trim()),
            folder,
            '${name}_${index++}',
            id,
            run,
            depth + 1,
          );
          updated = local.split('/').last;
        } else {
          for (final match in RegExp('URI="([^"]+)"').allMatches(line)) {
            final local = await _downloadResource(
              uri.resolve(match.group(1)!),
              folder,
              '${name}_${index++}',
              id,
              run,
              depth + 1,
            );
            updated = updated.replaceFirst(
              match.group(0)!,
              'URI="${local.split('/').last}"',
            );
          }
        }
        output.add(updated);
      }
      await file.writeAsString(output.join('\n'));
    }
    if (depth == 0) {
      totalBytes[id] = downloadedBytes[id] ?? bytes;
    }
    notifyListeners();
    return file.path;
  }
}

class _CacheAccount {
  _CacheAccount(this.userId);
  final String? userId;
  bool suspended = false;
  final Map<String, Completer<void>> gates = {};
  Future<void>? _initialization;
  bool _initialized = false;
  final Map<String, CacheState> _states = {};
  // 保持开始下载和入队的先后顺序。
  final Set<String> activeDownloads = {};
  final Set<String> waitingDownloads = {};
  final Set<String> startedPlaybacks = {};
  final Map<String, CacheData> _records = {};
  final Set<String> _completed = {};
  final Map<String, double> progress = {};
  final Map<String, int> downloadedBytes = {}, totalBytes = {};
  final Map<String, DownloadTask> _tasks = {};
  final Map<String, Object> _runs = {};
  final Set<String> _hls = {};
  DateTime? _lastProgressWrite;

  final Map<String, int> _finishedBytes = {},
      _resourceCount = {},
      _finishedCount = {};
}
