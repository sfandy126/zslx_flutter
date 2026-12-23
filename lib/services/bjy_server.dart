import 'dart:async';

import 'package:bjy_liveui_flutter/bjy_liveui_flutter.dart';
import 'package:bjy_playbackui_flutter/bjy_playbackui_flutter.dart';

import '../utils/utils.dart';

class BjyServer {
  BjyServer._();

  static final BJYLiveUIFlutter _liveSdk = BJYLiveUIFlutter();
  static final BJYPlaybackUIFlutter _playbackSdk = BJYPlaybackUIFlutter();
  static final RoomListener _roomListener = _BjyRoomListener();
  static bool _initialized = false;
  static final Map<String, Completer<String>> _downloads = {};

  static void initialize() {
    final domain = MDEnv.bjyAppId;
    if (_initialized) {
      return;
    }
    _liveSdk.setRoomListener(_roomListener);
    _liveSdk.initSDK(domain);
    _playbackSdk.initSDK(domain);
    _initialized = true;
  }

  static Future<bool> loadAndToLive({
    required Map<String, dynamic> params,
  }) async {
    _ensureInitialized();
    MDTotast.showLoading();
    late final MDResult result;
    try {
      result = await MDPost.sendApiSession(cmd: .cmdLive, params: params);
    } catch (error) {
      Utils.log('BjyServer load live failed: $error');
      MDTotast.error('直播加载失败，请稍后重试');
      return false;
    } finally {
      MDTotast.hideLoading();
    }
    if (!result.isSuccess) {
      MDTotast.error(result.msg ?? '直播加载失败');
      return false;
    }

    final live = BjyLive.fromJson(_mapFrom(result.data?['live_data']));
    if (live.room.isEmpty) {
      MDTotast.error('直播未开始～');
      return false;
    }

    _enterLive(live);
    return true;
  }

  static Future<bool> loadAndToPlayback({
    required Map<String, dynamic> params,
  }) async {
    _ensureInitialized();
    MDTotast.showLoading();
    late final MDResult result;
    try {
      result = await MDPost.sendApiSession(cmd: .cmdPlayback, params: params);
    } catch (error) {
      Utils.log('BjyServer load playback failed: $error');
      MDTotast.error('回放加载失败，请稍后重试');
      return false;
    } finally {
      MDTotast.hideLoading();
    }
    if (!result.isSuccess) {
      MDTotast.error(result.msg ?? '回放加载失败');
      return false;
    }

    final playback = BjyPlayback.fromJson(_mapFrom(result.data?['hf_data']));
    if (playback.room.isEmpty) {
      MDTotast.error('没有生成回放～');
      return false;
    }
    if (playback.token.isEmpty) {
      MDTotast.error('token失效～');
      return false;
    }

    return enterPlayback(playback);
  }

  /// 进入回放，回放信息无效时返回 false
  static bool enterPlayback(BjyPlayback playback) {
    _ensureInitialized();
    if (playback.room.isEmpty || playback.token.isEmpty) {
      MDTotast.error('回放信息无效');
      return false;
    }

    final config = <String, dynamic>{
      'userId': playback.number.isNotEmpty
          ? playback.number
          : MDUser.defualt.uid ?? '',
      'userName': playback.name.isNotEmpty
          ? playback.name
          : MDUser.defualt.nick ?? '',
      'session_id': '0', //百家云 Android 原生层会把 session_id 解析为 Long,没有 session 时必须传 "0"，传 null 会导致启动闪退。
      'supportLooping': true,
      'supportBreakPointPlay': true,
      'supportBackgroundAudio': true,
    };
    try {
      _playbackSdk.startPlayback(playback.room, playback.token, config);
    } catch (error) {
      Utils.log('BjyServer enter playback failed: $error');
      MDTotast.error('回放打开失败，请稍后重试');
      return false;
    }
    return true;
  }

  static Future<String> downloadPlayback({
    required Map<String, dynamic> params,
    required void Function(double) onProgress,
    Future<void> Function(String)? onReady,
    void Function(int, int)? onBytes,
  }) async {
    _ensureInitialized();
    final result = await MDPost.sendApiSession(
      cmd: .cmdPlayback,
      params: params,
    );
    if (!result.isSuccess) throw StateError(result.msg ?? '回放加载失败');
    final playback = BjyPlayback.fromJson(_mapFrom(result.data?['hf_data']));
    if (playback.room.isEmpty || playback.token.isEmpty) {
      throw StateError('回放信息无效');
    }
    final completer = Completer<String>();
    await onReady?.call(playback.room);
    _downloads[playback.room] = completer;
    _playbackSdk.downloadPlayback(
      playback.room,
      '0',
      playback.token,
      (downloaded, total) {
        onBytes?.call(downloaded, total);
        if (total > 0) onProgress(downloaded / total);
      },
      (state, message) {
        if (completer.isCompleted) return;
        if (state == BJYDownloadTaskState.Completed) {
          completer.complete(playback.room);
        }
        if (state == BJYDownloadTaskState.Error) {
          completer.completeError(StateError(message));
        }
      },
    );
    try {
      return await completer.future;
    } finally {
      if (_downloads[playback.room] == completer) {
        _downloads.remove(playback.room);
      }
    }
  }

  static void pausePlaybackDownload(String room) {
    _ensureInitialized();
    _playbackSdk.pauseDownloadWithRoomIDAndSessionID(room, '0');
  }

  static void detachPlaybackDownload(String room) {
    final completion = _downloads.remove(room);
    if (completion != null && !completion.isCompleted) {
      completion.completeError(StateError('下载已暂停'));
    }
  }

  static void resumePlaybackDownload(String room) {
    _ensureInitialized();
    _playbackSdk.startDownloadWithRoomIDAndSessionID(room, '0');
  }

  static void deletePlaybackDownload(String room) {
    _ensureInitialized();
    _playbackSdk.cancelDownloadWithRoomIDAndSessionID(room, '0');
    final completion = _downloads.remove(room);
    if (completion != null && !completion.isCompleted) {
      completion.completeError(StateError('下载已删除'));
    }
  }

  static void playLocalPlayback(String room) {
    _ensureInitialized();
    _playbackSdk.startLocalPlayback(room, '0', {
      'userId': MDUser.defualt.uid ?? '',
      'userName': MDUser.defualt.nick ?? '',
    });
  }

  static void _enterLive(BjyLive live) {
    _liveSdk.startLiveBySignWithLayoutTemplateAndRoomIDAndSignAndUserInfo(
      live.type == 2
          ? BJYUILayoutTemplate.Professional
          : BJYUILayoutTemplate.Triple,
      live.room,
      live.sign,
      {
        'name': live.name,
        'number': live.number,
        'type': live.role,
        'avatar': live.avatar,
        'groupId': live.group,
      },
    );
  }

  static void _ensureInitialized() {
    if (!_initialized) {
      initialize();
    }
  }
}

class _BjyRoomListener implements RoomListener {
  @override
  void onEnterRoomFail(int code, String errorDescription) {
    Utils.log('BJY live room entry failed ($code): $errorDescription');
  }

  @override
  void onEnterRoomSuccess() {}

  @override
  void onExitRoom(int code, String errorDescription) {}
}

class BjyLive {
  const BjyLive({
    this.sign = '',
    this.room = '',
    this.name = '',
    this.number = '',
    this.avatar = '',
    this.lamp,
    this.group = 0,
    this.type = 0,
    this.role = 0,
  });

  final String sign;
  final String room;
  final String name;
  final String number;
  final String avatar;
  final String? lamp;
  final int group;
  final int type;
  final int role;

  factory BjyLive.fromJson(Map<String, dynamic> json) {
    return BjyLive(
      sign: _stringFrom(json, const ['apiSign', 'sign']),
      group: _intFrom(json, const ['groupID', 'group']),
      room: _stringFrom(json, const ['roomID', 'room']),
      type: _intFrom(json, const ['bj_type', 'type']),
      role: _intFrom(json, const ['userRole', 'role']),
      name: _stringFrom(json, const ['userName', 'name']),
      number: _stringFrom(json, const ['userNumber', 'number']),
      avatar: _stringFrom(json, const ['userAvatar', 'avatar']),
      lamp: _nullableStringFrom(json, const ['customLampContent', 'lamp']),
    );
  }
}

class BjyPlayback {
  const BjyPlayback({
    this.token = '',
    this.room = '',
    this.name = '',
    this.number = '',
    this.avatar = '',
  });

  final String token;
  final String room;
  final String name;
  final String number;
  final String avatar;

  factory BjyPlayback.fromJson(Map<String, dynamic> json) {
    final room = _stringFrom(json, const ['hf_room_id', 'room']);
    return BjyPlayback(
      token: _stringFrom(json, const ['hf_token', 'token']),
      room: room.isNotEmpty ? room : _stringFrom(json, const ['room_id']),
      name: _stringFrom(json, const ['user_name', 'name']),
      number: _stringFrom(json, const ['user_number', 'number']),
      avatar: _stringFrom(json, const ['user_avatar', 'avatar']),
    );
  }
}

Map<String, dynamic> _mapFrom(Object? value) {
  if (value is! Map) return const {};
  return value.map((key, value) => MapEntry(key.toString(), value));
}

Object? _firstValue(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value != null) return value;
  }
  return null;
}

String _stringFrom(Map<String, dynamic> json, List<String> keys) =>
    _firstValue(json, keys)?.toString() ?? '';

String? _nullableStringFrom(Map<String, dynamic> json, List<String> keys) {
  final value = _firstValue(json, keys);
  return value?.toString();
}

int _intFrom(Map<String, dynamic> json, List<String> keys) {
  final value = _firstValue(json, keys);
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
