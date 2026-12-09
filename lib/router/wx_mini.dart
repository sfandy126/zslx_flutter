import 'package:flutter/foundation.dart';
import 'package:fluwx/fluwx.dart';

import '../utils/utils.dart';

class WxMini {
  WxMini._();

  static final Fluwx _fluwx = Fluwx();
  static bool _registered = false;
  static Future<bool>? _registration;

  static Future<bool> _register() async {
    if (_registered) return true;
    final pending = _registration ??= _fluwx.registerApi(
      appId: 'wx4bddc0d3d10d3d0a',
      universalLink: 'https://www.zhuoshilx.com/',
    );
    try {
      _registered = await pending;
      return _registered;
    } finally {
      if (identical(_registration, pending)) _registration = null;
    }
  }

  /// 跳转至小程序，wxId、wxPath，wxPath追加id=用户id
  static Future<bool> openWxMini(
    String? wxId,
    String? wxPath, {
    Map<String, Object?>? extDic,
  }) async {
    final app = wxId?.trim() ?? '';
    final path = wxPath?.trim() ?? '';
    if (app.isEmpty || path.isEmpty) return false;
    try {
      final targetPath = resolvePath(path, MDUser.defualt.uid, extDic: extDic);
      if (targetPath == null) return false;
      if (!await _register()) {
        Utils.log('WxMini open failed: WeChat registration failed');
        return false;
      }
      if (!await _fluwx.isWeChatInstalled) {
        Utils.log('WxMini open failed: WeChat not installed');
        return false;
      }
      return await _fluwx.open(
        target: MiniProgram(
          username: app,
          path: targetPath,
          miniProgramType: WXMiniProgramType.release,
        ),
      );
    } catch (error) {
      Utils.log('WxMini open failed: $error');
      return false;
    }
  }

  /// 按查询参数追加当前用户 id，随后追加扩展参数。
  @visibleForTesting
  static String? resolvePath(
    String path,
    String? userId, {
    Map<String, Object?>? extDic,
  }) {
    final uid = userId?.trim() ?? '';
    if (uid.isEmpty) return null;
    // 参数放在锚点之前，避免被当作 fragment 内容。
    final fragmentIndex = path.indexOf('#');
    final base = fragmentIndex < 0 ? path : path.substring(0, fragmentIndex);
    final fragment = fragmentIndex < 0 ? '' : path.substring(fragmentIndex);
    final separator = !base.contains('?')
        ? '?'
        : base.endsWith('?') || base.endsWith('&')
        ? ''
        : '&';
    final params = <String>['id=${Uri.encodeQueryComponent(uid)}'];
    if (extDic != null && extDic.isNotEmpty) {
      params.addAll(
        extDic.entries.map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value?.toString() ?? '')}',
        ),
      );
    }
    return '$base$separator${params.join('&')}$fragment';
  }
}
