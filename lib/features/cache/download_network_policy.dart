import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DownloadNetworkPolicy extends ChangeNotifier {
  DownloadNetworkPolicy({Future<List<ConnectivityResult>> Function()? network})
    : _network = network ?? Connectivity().checkConnectivity;
  static final instance = DownloadNetworkPolicy();
  static const storageKey = 'allow_cellular_download_key';
  final Future<List<ConnectivityResult>> Function() _network;
  bool _allowed = false;
  bool get allowed => _allowed;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getBool(storageKey) ?? false;
    if (_allowed != value) {
      _allowed = value;
      notifyListeners();
    }
  }

  Future<void> setAllowed(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(storageKey, value)) throw StateError('下载设置保存失败');
    _allowed = value;
    notifyListeners();
  }

  Future<bool> mayDownload({Future<bool> Function()? confirm}) async {
    final network = await _network();
    if (network.isEmpty ||
        network.every((value) => value == ConnectivityResult.none)) {
      return false;
    }
    final cellular =
        network.contains(ConnectivityResult.mobile) &&
        !network.contains(ConnectivityResult.wifi) &&
        !network.contains(ConnectivityResult.ethernet);
    if (!cellular) return true;
    await load();
    if (allowed) return true;
    if (confirm == null || !await confirm()) return false;
    await setAllowed(true);
    return true;
  }
}
