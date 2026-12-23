import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' show parseFragment;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/dialog.dart';
import '../../widgets/image_preview.dart';
import 'practice_paged_list.dart' show practiceDate;
import 'practice_progress.dart';

part 'practice_question_content.dart';
part 'practice_report.dart';

typedef _Data = Map<String, dynamic>;
const _ink = AppColors.practiceInk;
const _muted = AppColors.practiceMuted;
const _green = AppColors.practiceStudy;
const _red = AppColors.coralOrange;
const _caption = TextStyle(fontSize: 12, color: _muted);
const _line = Divider(height: 1, color: AppColors.liveCardBorder);

class PracticeSessionPage extends StatefulWidget {
  const PracticeSessionPage({super.key, required this.params});
  final Map<String, dynamic> params;
  @override
  State<PracticeSessionPage> createState() => _PracticeSessionPageState();
}

class _PracticeSessionPageState extends State<PracticeSessionPage> {
  late final PracticeProgress _progress;
  final _pendingRequests = <String, String>{};
  final _feedbackKey = GlobalKey();
  final _scroll = ScrollController();
  _Data _session = {}, _question = {};
  List<String> _card = [];
  int _position = 1;
  bool _busy = false;
  String? _error;
  String get _id => _session.mdStringOr('session_id');
  String get _qid => _question.mdStringOr('question_id');
  bool get _study => (_session['mode'] ?? widget.params['mode']) == 'study';
  String get _mode => _study ? 'study' : 'practice';
  String get _modeName => _study ? '背题' : '做题';
  bool get _finished => _session['status'] == 'finished';
  bool get _report => _finished && _question.isEmpty;
  bool get _review => _finished && !_report;
  bool get _answered => _card[_position - 1] != 'pending';
  bool get _locked => _finished || _answered;
  int get _remaining => _card.where((v) => v == 'pending').length;
  String get _endLabel => _study ? '结束背题' : '结束练习';
  String get _returnLabel => _study ? '返回记录' : '返回报告';
  _Data get _version => {'session_id': _id, 'revision': _session['revision']};
  Set<String> get _selected => _locked
      ? (_question.mdAs<List>('selected_keys') ?? [])
            .whereType<String>()
            .toSet()
      : _progress.choices(_id, _qid);
  _Data? get _feedback =>
      _study || !_locked ? null : _question.mdAs<_Data>('feedback');

  @override
  void initState() {
    super.initState();
    _progress =
        context.read<PracticeProgress?>() ??
        PracticeProgress(MDUser.defualt.uid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // 同一写操作重试时复用 request_id。版本冲突时读取服务器进度，不重放答案。
  Future<_Data?> _request(MDCmd cmd, _Data params) async {
    if (_busy || !mounted) return null;
    final key = jsonEncode([cmd.value, params]);
    setState(() {
      _busy = true;
      _error = null;
    });
    MDTotast.showLoading();
    final MDResult result;
    try {
      result = await MDPost.sendApiSession(
        cmd: cmd,
        params: {
          ...params,
          if (cmd != MDCmd.cmdPracticeView)
            'request_id': _pendingRequests.putIfAbsent(
              key,
              () => const Uuid().v4(),
            ),
        },
      );
    } finally {
      MDTotast.hideLoading();
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return null;
    if (result.state == ResultState.outed) {
      await AppRouter.pushNamed(context, RouterNames.login);
      if (mounted) AppRouter.pop(context);
      return null;
    }
    if (_progress.uid != MDUser.defualt.uid) {
      AppRouter.pop(context);
      return null;
    }
    if (!result.isSuccess) {
      if (params.containsKey('revision') &&
          const {
            '409',
            'REVISION_CONFLICT',
            'ALREADY_ANSWERED',
            'SESSION_FINISHED',
          }.contains(result.code)) {
        _pendingRequests.remove(key);
        if (await _resume(_id)) MDTotast.message('已同步最新进度');
        return null;
      }
      _fail(result.msg ?? '操作失败，请重试');
      return null;
    }
    _pendingRequests.remove(key);
    return result.data ?? {};
  }

  void _fail(String message) {
    if (_session.isEmpty) setState(() => _error = message);
    MDTotast.error(message);
  }

  void _load() {
    if (widget.params.containsKey('session_id')) {
      _resume(widget.params.mdStringOr('session_id'));
    } else {
      _start(widget.params);
    }
  }

  Future<bool> _resume(String id) async {
    final data = await _request(.cmdPracticeView, {'session_id': id});
    return data != null && _install(data, id: id, mode: _mode);
  }

  Future<void> _start(_Data params) async {
    final data = await _request(.cmdPracticeStart, params);
    if (data == null ||
        !_install(
          data,
          mode: params.mdStringOr('mode'),
          source: params.mdStringOr('source'),
        )) {
      return;
    }
    if (params.containsKey('switch_from')) _progress.study = _study;
    final skipped = data.mdIntOr('skipped_count');
    if (skipped > 0) MDTotast.message('已跳过 $skipped 道下架题');
  }

  bool _install(
    _Data data, {
    required String mode,
    String id = '',
    String source = '',
    bool ended = false,
  }) {
    final card = data.mdAs<List>('card')?.whereType<String>().toList() ?? [];
    final done =
        ended || data['status'] == 'finished' || data['finished_at'] != null;
    final question = data.mdAs<_Data>('question');
    final position = data.mdIntOr('position', 1);
    final sessionId = data.mdStringOr('session_id', id);
    if (sessionId.isEmpty ||
        card.isEmpty ||
        (!done &&
            (position < 1 ||
                position > card.length ||
                data['revision'] == null ||
                question == null ||
                question.mdStringOr('question_id').isEmpty))) {
      _fail('练习数据不完整，请重试');
      return false;
    }
    setState(() {
      _session = {
        'mode': mode,
        'source': source,
        ...data,
        'session_id': sessionId,
        'status': done ? 'finished' : 'active',
      };
      _card = card;
      _position = done ? 1 : position;
      _question = done ? {} : question!;
      if (done) _progress.finish(sessionId);
    });
    _top();
    return true;
  }

  Future<void> _jump(int number) async {
    if (number < 1 || number > _card.length) return;
    final data = await _request(.cmdPracticeView, {
      'session_id': _id,
      'position': number,
      if (!_finished) 'revision': _session['revision'],
    });
    if (data == null) return;
    if (data.mdStringOr('question_id').isEmpty) {
      _fail('题目数据异常');
      return;
    }
    setState(() {
      _question = data;
      _position = number;
    });
    _top();
  }

  int? get _nextPending {
    for (var offset = 1; offset < _card.length; offset++) {
      final index = (_position - 1 + offset) % _card.length;
      if (_card[index] == 'pending') return index + 1;
    }
    return null;
  }

  void _select(String key) {
    if (_locked || _busy) return;
    final keys = _question['kind'] == 'multi' ? {..._selected} : <String>{};
    if (!keys.remove(key)) keys.add(key);
    setState(() => _progress.save(_id, _qid, keys));
  }

  Future<void> _submit() async {
    if (_locked || _selected.isEmpty) return;
    final keys = _selected.toList()..sort();
    final data = await _request(.cmdPracticeAnswer, {
      ..._version,
      'position': _position,
      'question_id': _qid,
      'selected_keys': keys,
    });
    if (data == null) return;
    if (data['revision'] == null ||
        (!_study && (data['correct'] == null || data['keys'] is! List))) {
      await _resume(_id);
      return;
    }
    setState(() {
      _session['revision'] = data['revision'];
      _question['selected_keys'] = keys;
      _progress.save(_id, _qid, {});
      _card[_position - 1] = _study
          ? 'recorded'
          : data.mdBoolOr('correct')
          ? 'right'
          : 'wrong';
      if (!_study) _question['feedback'] = data;
    });
    if (_study) {
      final next = _nextPending;
      if (next != null) await _jump(next);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final feedback = _feedbackKey.currentContext;
        if (feedback != null) {
          Scrollable.ensureVisible(
            feedback,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _switchMode() async {
    final target = _study ? '做题' : '背题';
    final message = '当前$_modeName进度会保留。将单独记录$target进度。';
    final hint = _study ? '做题时每题确认后显示对错、答案和解析。' : '背题时只保存选择，不判分，也不更新错题本。';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        );
        void close() => Navigator.pop(ctx, false);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 24,
          ),
          constraints: const BoxConstraints(maxWidth: 360),
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '切换到$target模式？',
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      alignment: Alignment.centerRight,
                      padding: EdgeInsets.zero,
                      style: IconButton.styleFrom(
                        overlayColor: AppColors.transparent,
                      ),
                      onPressed: close,
                      icon: const Icon(Icons.close, color: _muted, size: 21),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.left,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 24, bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.practiceHintBackground,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    hint,
                    textAlign: TextAlign.left,
                    style: const TextStyle(
                      color: AppColors.practiceHintText,
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: close,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.theme,
                        backgroundColor: AppColors.blueWhite,
                        overlayColor: AppColors.transparent,
                        minimumSize: const Size(68, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(color: AppColors.paleBlue),
                        shape: shape,
                      ),
                      child: const Text('取消'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                        foregroundColor: AppColors.white,
                        backgroundColor: AppColors.theme,
                        overlayColor: AppColors.transparent,
                        minimumSize: const Size(106, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: shape,
                      ),
                      child: Text('切换到$target'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (ok == true && mounted) {
      await _start({'mode': _study ? 'practice' : 'study', 'switch_from': _id});
    }
  }

  Future<void> _finish() async {
    if (_finished || _busy) return;
    final done = _card.length - _remaining;
    final ok = await MDDialog.show(
      context,
      title: _study ? '结束本次背题？' : '结束本次练习？',
      content: _study
          ? '已完成 $done 题，未答 $_remaining 题。只保存已确认的选择，结束后仍可回顾。'
          : '已答 $done 题，还有 $_remaining 题未答。未确认的选择按未答处理，不计入正确率。交卷后无法修改答案。',
      buttons: _study ? ['继续背题', '结束背题'] : ['继续答题', '生成报告'],
      barrierDismissible: true,
    );
    if (!ok || !mounted) return;
    final data = await _request(.cmdPracticeFinish, _version);
    if (data == null) return;
    if (!_install(
      data,
      mode: _mode,
      id: _id,
      source: _session.mdStringOr('source'),
      ended: true,
    )) {
      await _resume(_id);
    }
  }

  Future<void> _favorite() async {
    final value = !_question.mdBoolOr('favorite');
    final result = await _request(.cmdPracticeSetFavorite, {
      'question_id': _qid,
      'favorite': value,
    });
    if (result == null) return;
    setState(() => _question['favorite'] = value);
    MDTotast.message(value ? '已加入我的收藏' : '已取消收藏');
  }

  void _showReport() {
    setState(() => _question = {});
    _top();
  }

  Future<void> _sheet(BuildContext themedContext) async {
    final result = await showModalBottomSheet<int>(
      context: themedContext,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(themedContext).height * .85,
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: _AnswerCard(
            card: _card,
            study: _study,
            position: _position,
            onJump: (i) => Navigator.pop(ctx, i),
            onClose: () => Navigator.pop(ctx),
            onFinish: _finished ? null : () => Navigator.pop(ctx, 0),
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result == 0) {
      await _finish();
    } else if (result != _position) {
      await _jump(result);
    }
  }

  Widget _action() {
    final next = _nextPending;
    String label;
    VoidCallback? run;
    if (!_locked) {
      label = _study ? (next == null ? '确认作答' : '确认并下一题') : '确认答案';
      run = _selected.isEmpty ? null : _submit;
    } else if (_study && !_finished && next == null) {
      label = '完成背题';
      run = _finish;
    } else if (_position < _card.length) {
      label = '下一题';
      run = () => _jump(_position + 1);
    } else if (_finished) {
      label = _returnLabel;
      run = _showReport;
    } else if (next != null) {
      label = '去未答题';
      run = () => _jump(next);
    } else {
      label = '查看报告';
      run = _finish;
    }
    return FilledButton(
      onPressed: run,
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
    );
  }

  Widget _controls() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          flex: 10,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => _sheet(context),
              child: const FittedBox(
                child: Row(
                  children: [
                    Icon(Icons.grid_view_rounded, size: 17),
                    SizedBox(width: 4),
                    Text('答题卡'),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 9,
          child: OutlinedButton(
            onPressed: _position == 1 ? null : () => _jump(_position - 1),
            child: const Text('上一题'),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(flex: 14, child: _action()),
      ],
    ),
  );

  Widget _meta() {
    final kind = switch (_question['kind']) {
      'multi' => '多选题',
      'judge' => '判断题',
      _ => '单选题',
    };
    final hint = _study
        ? (_answered
              ? '已记录'
              : _finished
              ? '未答'
              : '只记进度')
        : _finished
        ? '回顾'
        : _question['kind'] == 'multi'
        ? '多选、少选均错'
        : '逐题判分';
    final saved = _question.mdBoolOr('favorite');
    String fmt(int n) => n.toString().padLeft(2, '0');
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.blueWhite,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            kind,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.theme,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text.rich(
          TextSpan(
            text: fmt(_position),
            style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
            children: [
              TextSpan(text: ' / ${fmt(_card.length)}', style: _caption),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(hint, style: _caption)),
        if (!saved && !_question.mdBoolOr('available', true))
          const Text('已下架', style: _caption)
        else
          TextButton.icon(
            onPressed: _favorite,
            style: TextButton.styleFrom(
              foregroundColor: saved ? AppColors.goldenOrange : _muted,
              padding: EdgeInsets.zero,
            ),
            icon: Icon(
              saved ? Icons.star_rounded : Icons.star_border_rounded,
              size: 22,
            ),
            label: Text(
              saved ? '已收藏' : '收藏',
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _option(_Data item) {
    final key = item.mdStringOr('key');
    final checked = _selected.contains(key);
    final correct = _feedback?.mdAs<List>('keys')?.contains(key) ?? false;
    final wrong = checked && _feedback != null && !correct;
    final highlighted = correct || checked;
    final color = correct
        ? _green
        : wrong
        ? _red
        : AppColors.theme;
    final background = correct
        ? AppColors.liveTagMint
        : wrong
        ? AppColors.liveIconBackground
        : AppColors.blueWhite;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Semantics(
        selected: checked,
        button: true,
        child: InkWell(
          onTap: _locked ? null : () => _select(key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
            decoration: BoxDecoration(
              color: highlighted ? background : AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: highlighted ? color : AppColors.liveCardBorder,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 29,
                  height: 29,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: highlighted ? color : AppColors.white,
                    borderRadius: BorderRadius.circular(
                      _question['kind'] == 'multi' ? 7 : 16,
                    ),
                    border: Border.all(
                      color: highlighted ? color : AppColors.border,
                    ),
                  ),
                  child: Text(
                    key,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: highlighted ? AppColors.white : _ink,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.mdStringOr('content'),
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                ),
                if (highlighted && !_study)
                  Icon(
                    wrong ? Icons.close : Icons.check,
                    size: 18,
                    color: color,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _analysis(_Data feedback, Widget content) {
    final right = _card[_position - 1] == 'right';
    final keys = feedback.mdAs<List>('keys') ?? [];
    return Container(
      key: _feedbackKey,
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.blueWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                !_answered
                    ? '未作答'
                    : right
                    ? '回答正确'
                    : '回答错误',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: !_answered
                      ? _muted
                      : right
                      ? _green
                      : _red,
                ),
              ),
              Text(
                '正确答案 ${keys.join('、')}',
                style: const TextStyle(color: _ink, fontSize: 13),
              ),
              Text(
                '你的答案 ${_answered ? _selected.join('、') : '—'}',
                style: const TextStyle(color: _ink, fontSize: 13),
              ),
            ],
          ),
          if (feedback.mdStringOr('analysis').isNotEmpty) ...[
            const SizedBox(height: 10),
            _line,
            const SizedBox(height: 9),
            Text(
              '解析',
              style: TextStyle(
                color: AppColors.theme,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            content,
          ],
        ],
      ),
    );
  }

  Widget _quiz() {
    final stem = _question.mdStringOr('stem');
    final feedback = _feedback;
    final gallery = _QuestionGallery(
      stem,
      feedback?.mdStringOr('analysis') ?? '',
    );
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _meta(),
                Text(_question.mdStringOr('category_path'), style: _caption),
                if (_study)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.liveTagMint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.menu_book_outlined,
                          size: 16,
                          color: _green,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _answered
                                ? '已记录你的选择，背题不判分。'
                                : _finished
                                ? '本题未作答。'
                                : '仅记录选择，不显示答案和解析。',
                            style: const TextStyle(color: _green, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 13),
                gallery.content(context, number: _position),
                const SizedBox(height: 17),
                for (final item
                    in _question.mdAs<List>('options')?.whereType<_Data>() ??
                        const <_Data>[])
                  _option(item),
                if (feedback != null)
                  _analysis(feedback, gallery.content(context)),
              ],
            ),
          ),
        ),
        _line,
        _controls(),
      ],
    );
  }

  Widget _body() {
    if (_session.isEmpty) {
      if (_error == null) return const SizedBox.shrink();
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: _caption),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _load, child: const Text('重新加载')),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.liveCardBorder),
      ),
      child: _report
          ? _Report(
              session: _session,
              card: _card,
              study: _study,
              controller: _scroll,
              onJump: _jump,
              onRetry: (wrong) => _start({
                'mode': _mode,
                'source': wrong ? 'retry_wrong' : 'retry',
                'parent_id': _id,
              }),
            )
          : _quiz(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    const padding = EdgeInsets.symmetric(horizontal: 7);
    const size = Size(0, 43);
    final buttonText = base.textTheme.labelLarge?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    final theme = base.copyWith(
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.transparent,
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.theme,
          overlayColor: AppColors.transparent,
          padding: padding,
          minimumSize: size,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.theme,
          overlayColor: AppColors.transparent,
          padding: padding,
          minimumSize: size,
          shape: shape,
          side: const BorderSide(color: AppColors.paleBlue),
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.theme,
          foregroundColor: AppColors.white,
          overlayColor: AppColors.transparent,
          padding: padding,
          minimumSize: size,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
    );
    return Theme(
      data: theme,
      child: PopScope<bool>(
        canPop: !_review,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && _review) _showReport();
        },
        child: Scaffold(
          backgroundColor: AppColors.blueWhite,
          appBar: MDAppBar(
            title: _report
                ? (_study ? '背题记录' : '练习报告')
                : _session.mdStringOr('title', _modeName),
            titleColor: _ink,
            titleFontWeight: FontWeight.w700,
            centerTitle: false,
            backgroundColor: AppColors.blueWhite,
            onBackPressed: _review ? _showReport : null,
            actions: [
              if (_report)
                TextButton(
                  onPressed: () => AppRouter.pop(context, true),
                  child: const Text('刷题首页'),
                )
              else if (_question.isNotEmpty) ...[
                TextButton(
                  onPressed: _review ? null : _switchMode,
                  style: TextButton.styleFrom(
                    foregroundColor: _study ? _green : AppColors.practiceBlue,
                    disabledForegroundColor: _study
                        ? _green
                        : AppColors.practiceBlue,
                    backgroundColor: _study
                        ? AppColors.liveTagMint
                        : AppColors.white,
                    minimumSize: const Size(0, 32),
                    shape: shape,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_modeName${_review ? '回顾' : '模式'}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      if (!_review)
                        const Icon(Icons.keyboard_arrow_down, size: 16),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _review ? _showReport : _finish,
                  child: Text(_review ? _returnLabel : _endLabel),
                ),
              ],
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: AbsorbPointer(absorbing: _busy, child: _body()),
          ),
        ),
      ),
    );
  }
}
