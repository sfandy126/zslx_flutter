import 'package:flutter/foundation.dart';

/// 仅在应用运行期间保留未确认的选择。已确认的答案始终以接口为准。
class PracticeProgress extends ChangeNotifier {
  PracticeProgress(this.uid);
  final String? uid;
  bool? _study;
  bool? get study => _study;
  set study(bool? value) {
    if (_study == value) return;
    _study = value;
    notifyListeners();
  }

  final _drafts = <String, Map<String, Set<String>>>{};

  Set<String> choices(String session, String question) =>
      _drafts[session]?[question] ?? const {};

  void save(String session, String question, Set<String> keys) {
    if (keys.isEmpty) {
      _drafts[session]?.remove(question);
      if (_drafts[session]?.isEmpty ?? false) _drafts.remove(session);
    } else {
      (_drafts[session] ??= {})[question] = keys;
    }
  }

  void finish(String session) => _drafts.remove(session);
}
