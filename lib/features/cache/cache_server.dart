import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/bjy_server.dart';
import 'cache_data.dart';

/// 全局下载状态；页面退出后任务继续，完成信息持久保存。
class CacheServer extends ChangeNotifier {
  CacheServer._({this._queryTasks, this._pauseTask});
  @visibleForTesting
  factory CacheServer.forTesting({
    required Future<List<Task>> Function(String) queryTasks,
    required Future<bool> Function(Task) pauseTask,
  }) => CacheServer._(queryTasks: queryTasks, pauseTask: pauseTask);
  final Future<List<Task>> Function(String)? _queryTasks;
  final Future<bool> Function(Task)? _pauseTask;
  static final instance = CacheServer._();
  final Map<CacheType, String> _lastCourseDiagnostics = {};
  _CacheAccount _account = _CacheAccount(null);
  final Map<String, _CacheAccount> _accounts = {};
  final Map<String, Completer<TaskStatusUpdate>> _taskResults = {};
  Future<void> _binding = Future.value();
  bool _switching = false;
  String? get userId => _account.userId;
  String get _storageKey =>
      'course_video_caches_v2_${Uri.encodeComponent(userId ?? "anonymous")}';
  String _folderName(String id) =>
      '${Uri.encodeComponent(userId ?? "anonymous")}/${Uri.encodeComponent(id)}';

  Future<void> bindUser(String? id) {
    final normalized = id == null || id.isEmpty || id == '0' ? null : id;
    final next = _binding.catchError((Object _) {}).then((_) async {
      if (userId == normalized) return;
      _switching = true;
      try {
        if (_initialization != null) await _initialization;
        await pauseAll();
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
    _binding = next;
    return next;
  }

  Future<void> pauseAll() async {
    final account = _account;
    account.suspended = true;
    for (final id in account._runs.keys.toList()) {
      if (account._states[id] != CacheState.downloading) continue;
      try {
        await pause(id);
      } catch (_) {
        final task = account._tasks[id];
        if (task != null) await FileDownloader().cancelTaskWithId(task.taskId);
        account._runs.remove(id);
      }
      if (account._states[id] != CacheState.completed) {
        account._states[id] = CacheState.paused;
      }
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
        debugPrint('Cache native queue pause: $error');
      }
    }
    if (account._initialized) await _save();
    notifyListeners();
  }

  Future<void> _waitUntilResumed(String id, Object run) async {
    final account = _account;
    while (account.suspended || account._states[id] == CacheState.paused) {
      final gate = account.gates.putIfAbsent(id, () => Completer<void>());
      await gate.future;
      _checkRun(id, run);
    }
    _checkRun(id, run);
  }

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
        debugPrint("Cache progress save failed: $error");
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

  Future<void> pause(String id) async {
    final owner = _account;
    final data = _records[id];
    if (data == null || state(id) != CacheState.downloading) return;
    final task = _tasks[id];
    if (data.cacheType == CacheType.playback) {
      if (data.bjyIdentifier == null) return;
      BjyServer.pausePlaybackDownload(data.bjyIdentifier!);
    } else if (task == null || !await FileDownloader().pause(task)) {
      throw StateError('当前任务暂不支持暂停');
    }
    if (!identical(owner, _account) || _states[id] == CacheState.completed) {
      return;
    }
    _states[id] = CacheState.paused;
    await _save();
    notifyListeners();
  }

  Future<void> resume(String id) async {
    if (_switching || userId == null) throw StateError('请先登录');
    final owner = _account;
    _account.suspended = false;
    final data = _records[id];
    if (data == null) return;
    if (_runs.containsKey(id) && state(id) == CacheState.paused) {
      if (data.cacheType == CacheType.playback) {
        if (data.bjyIdentifier != null) {
          BjyServer.resumePlaybackDownload(data.bjyIdentifier!);
        }
      } else if (_tasks[id] != null &&
          !_account.gates.containsKey(id) &&
          !await FileDownloader().resume(_tasks[id]!)) {
        throw StateError('恢复失败，请稍后重试');
      }
      if (!identical(owner, _account)) return;
      _states[id] = CacheState.downloading;
      final gate = _account.gates.remove(id);
      if (gate != null && !gate.isCompleted) gate.complete();
      notifyListeners();
      return;
    }
    await download(
      data,
      playbackParams: data.cacheType == CacheType.playback
          ? {
              'type': data.type,
              'section_id': data.id,
              'get_hf_data_check': data.historyCheck ?? '',
            }
          : null,
    );
  }

  Future<void> delete(String id) async {
    if (_switching || userId == null) throw StateError('请先登录');
    final owner = _account;
    final folderName = _folderName(id);
    final data = _records[id];
    if (data == null) return;
    owner._runs.remove(id);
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
    owner._completed.remove(id);
    owner.progress.remove(id);
    owner.downloadedBytes.remove(id);
    owner.totalBytes.remove(id);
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
    if (kDebugMode) {
      Map<String, dynamic> summary(CacheData data) => {
        'courseId': data.courseId,
        'courseType': data.courseType,
        'courseName': data.courseName,
      };
      final diagnostic = jsonEncode({
        'cacheType': type.name,
        'completed': result.values
            .map(
              (videos) => {
                ...summary(videos.first),
                'count': videos.length,
                'sourceCourseIds': videos
                    .map((data) => data.sectionCourseId)
                    .toSet()
                    .toList(),
              },
            )
            .toList(),
        'pending': records(type, completed: false).map(summary).toList(),
      });
      if (_lastCourseDiagnostics[type] != diagnostic) {
        _lastCourseDiagnostics[type] = diagnostic;
        debugPrint('CACHE_COURSE_GROUPS $diagnostic');
      }
    }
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
    FileDownloader().registerCallbacks(
      group: 'course_cache_${Uri.encodeComponent(userId ?? 'anonymous')}',
      taskStatusCallback: (update) {
        if (update.status.isFinalState) {
          final result = _taskResults.remove(update.task.taskId);
          if (result != null && !result.isCompleted) result.complete(update);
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
          : json['state'] == 'paused'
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
  }) async {
    await initialize();
    if (_switching || userId == null) throw StateError('请先登录');
    if (data.userId != null && data.userId != userId) {
      throw StateError('下载不属于当前账号');
    }
    final account = _account;
    data = data.copyWith(userId: userId);
    account.suspended = false;
    final id = data.prid;
    final url = data.url;
    if (state(id) == CacheState.downloading ||
        state(id) == CacheState.completed ||
        _runs.containsKey(id)) {
      return;
    }
    final run = Object();
    _runs[id] = run;
    _states[id] = CacheState.downloading;
    progress[id] = 0;
    notifyListeners();
    try {
      _records.remove(id);
      _records[id] = data;
      downloadedBytes[id] = 0;
      totalBytes[id] = 0;
      _finishedBytes[id] = 0;
      _finishedCount[id] = 0;
      _resourceCount[id] = 1;
      if (data.url?.split('?').first.endsWith('.m3u8') == true) _hls.add(id);
      _completed.remove(id);
      notifyListeners();
      await _save();
      _checkRun(id, run);
      if (data.cacheType == CacheType.playback) {
        if (playbackParams == null) throw StateError('回放参数为空');
        final room = await BjyServer.downloadPlayback(
          params: playbackParams,
          onReady: (room) async {
            _checkRun(id, run);
            await _waitUntilResumed(id, run);
            _records[id] = data.copyWith(bjyIdentifier: room);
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
        final directory = await getApplicationSupportDirectory();
        final folder = Directory(
          '${directory.path}/course_cache/${_folderName(id)}',
        );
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
      await _save();
    } catch (_) {
      if (account._runs[id] == run) {
        account._states[id] = account.suspended
            ? CacheState.paused
            : CacheState.failed;
      }
    } finally {
      if (account._runs[id] == run) {
        account._runs.remove(id);
        account._tasks.remove(id);
        account._hls.remove(id);
      }
    }
    notifyListeners();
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
    await _waitUntilResumed(id, run);
    if (depth > 6) throw StateError('视频清单层级无效');
    final playlist = uri.path.toLowerCase().endsWith('.m3u8');
    final extension = uri.path.split('/').last.split('.').last;
    final safeExtension = RegExp(r'^[a-zA-Z0-9]{1,5}$').hasMatch(extension)
        ? extension
        : 'mp4';
    final filename = '$name.${playlist ? 'm3u8' : safeExtension}';
    final task = DownloadTask(
      url: uri.toString(),
      taskId:
          '${Uri.encodeComponent(userId!)}_${id}_${identityHashCode(run)}_$name',
      group: 'course_cache_${Uri.encodeComponent(userId ?? 'anonymous')}',
      filename: filename,
      metaData: jsonEncode({'user_id': userId, 'prid': id}),
      directory: folder.path,
      baseDirectory: BaseDirectory.root,
      updates: Updates.statusAndProgress,
      allowPause: true,
      retries: 3,
    );
    _tasks[id] = task;
    final completion = Completer<TaskStatusUpdate>();
    _taskResults[task.taskId] = completion;
    if (!await FileDownloader().enqueue(task)) {
      _taskResults.remove(task.taskId);
      throw StateError('无法创建下载任务');
    }
    final result = await completion.future;
    _checkRun(id, run);
    if (result.status != TaskStatus.complete) throw StateError('下载失败');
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
