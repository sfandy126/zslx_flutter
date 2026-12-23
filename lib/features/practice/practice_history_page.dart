import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/refresh_list_view.dart';
import 'practice_paged_list.dart' show practiceDate;

enum _HistoryFilter {
  all('全部'),
  active('进行中'),
  finished('已结束');

  const _HistoryFilter(this.label);
  final String label;
}

class PracticeHistoryPage extends StatefulWidget {
  const PracticeHistoryPage({super.key});

  @override
  State<PracticeHistoryPage> createState() => _PracticeHistoryPageState();
}

class _PracticeHistoryPageState extends State<PracticeHistoryPage> {
  static const _caption = TextStyle(
    color: AppColors.practiceMuted,
    fontSize: 12,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );
  static const _sources = {
    'category': '专项练习',
    'wrong': '错题本',
    'favorite': '我的收藏',
    'retry': '整场重练',
    'retry_wrong': '重练本场错题',
    'direct': '指定题目',
  };

  _HistoryFilter _filter = _HistoryFilter.all;

  static const _pageSize = 30;
  int _revision = 0;
  int? _total;
  bool _loginRequired = false;

  void _reload([_HistoryFilter? filter]) {
    setState(() {
      if (filter != null) {
        _filter = filter;
        _total = null;
      }
      _revision++;
    });
  }

  Future<RefreshResult<Map<String, dynamic>>> _load(int page) async {
    final revision = _revision;
    final result = await MDPost.sendApiSession(
      cmd: MDCmd.cmdPracticeSessions,
      params: {'status': _filter.name, 'page': page, 'page_size': _pageSize},
    );
    if (!mounted || revision != _revision) return RefreshResult.failed(null);
    if (_loginRequired != (result.state == ResultState.outed)) {
      setState(() => _loginRequired = result.state == ResultState.outed);
    }
    if (_loginRequired) {
      return RefreshResult.notLoggedIn(result.msg);
    }
    if (!result.isSuccess) return RefreshResult.failed(result.msg);
    final data = result.data;
    if (data == null || data['items'] is! List) {
      return RefreshResult.failed('练习记录数据异常');
    }
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    final total = data.mdIntOr('total', (page - 1) * _pageSize + items.length);
    if (_total != total) setState(() => _total = total);
    if (data.mdIntOr('page', page) != page) {
      return RefreshResult.success([], noMore: true);
    }
    return RefreshResult.success(
      items,
      noMore: items.isEmpty || (page - 1) * _pageSize + items.length >= total,
    );
  }

  Future<void> _open(Map<String, dynamic> item) async {
    final id = item.mdStringOr('session_id');
    if (id.isEmpty) {
      MDTotast.error('练习记录编号缺失');
      return;
    }
    final home = await AppRouter.pushNamed<bool>(
      context,
      RouterNames.practiceSession,
      extra: {'session_id': id, 'mode': item['mode']},
    );
    if (!mounted) return;
    if (home == true) {
      AppRouter.pop(context);
      return;
    }
    _reload();
  }

  Widget _chip(_HistoryFilter filter) {
    final selected = filter == _filter;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () {
          if (!selected) _reload(filter);
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          overlayColor: AppColors.transparent,
          backgroundColor: selected
              ? AppColors.lightTheme
              : AppColors.blueWhite,
          foregroundColor: selected ? AppColors.theme : AppColors.startCaption,
          side: BorderSide(
            color: selected ? AppColors.paleBlue : AppColors.transparent,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        child: Text(filter.label),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 7,
            runSpacing: 6,
            children: _HistoryFilter.values.map(_chip).toList(),
          ),
        ),
        const SizedBox(width: 6),
        if (_total != null) Text('$_total 场', style: _caption),
      ],
    ),
  );

  Widget _row(Map<String, dynamic> item) {
    final study = item['mode'] == 'study';
    final finished = item['status'] == 'finished';
    final card = item.mdAs<List>('card') ?? const [];
    final total = item.mdIntOr('total', card.length);
    final done = item.mdIntOr(
      'confirmed',
      card.where((state) => state != 'pending').length,
    );
    final accuracy = item.mdInt('accuracy');
    final mode = study ? '背题' : '做题';
    final action = switch ((finished, study)) {
      (true, true) => '查看记录',
      (true, false) => '查看报告',
      (false, _) when done < total => '继续$mode',
      (false, true) => '待完成',
      (false, false) => '待交卷',
    };
    final source = _sources[item['source']] ?? '练习';
    final date = practiceDate(item.mdStringOr('last_at'));
    final rate = accuracy == null ? '—' : '$accuracy%';
    return InkWell(
      onTap: () => _open(item),
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    date.isEmpty ? source : '$source · $date',
                    style: _caption,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7),
                          color: study
                              ? AppColors.liveTagMint
                              : AppColors.blueWhite,
                        ),
                        child: Text(
                          mode,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: study
                                ? AppColors.practiceStudy
                                : AppColors.practiceBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.mdStringOr('title'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.practiceInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    study
                        ? '已背 $done/$total 题'
                        : '已答 $done/$total 题 · 正确率 $rate',
                    style: _caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              action,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: finished ? AppColors.startCaption : AppColors.theme,
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 17,
              color: AppColors.practiceMuted,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.blueWhite,
    appBar: const MDAppBar(
      title: '练习记录',
      centerTitle: false,
      titleColor: AppColors.practiceInk,
      titleFontWeight: FontWeight.w700,
      backgroundColor: AppColors.blueWhite,
    ),
    body: SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.liveCardBorder),
        ),
        child: Column(
          children: [
            _header(),
            const Divider(height: 1, color: AppColors.liveCardBorder),
            Expanded(
              child: RefreshListView<Map<String, dynamic>>(
                key: ValueKey(_revision),
                padding: const EdgeInsets.only(bottom: 16),
                onData: _load,
                showDividers: true,
                dividerIndent: 0,
                dividerColor: AppColors.liveCardBorder,
                onLogin: () async {
                  await AppRouter.pushNamed(context, RouterNames.login);
                  if (mounted) _reload();
                },
                emptyBuilder: _loginRequired
                    ? null
                    : (_) => Column(
                        children: [
                          const SizedBox(height: 36),
                          const Icon(
                            Icons.description_outlined,
                            size: 36,
                            color: AppColors.practiceMuted,
                          ),
                          const SizedBox(height: 10),
                          const Text('暂无相关练习记录', style: _caption),
                          OutlinedButton(
                            onPressed: () => AppRouter.pop(context),
                            child: const Text('去刷题'),
                          ),
                        ],
                      ),
                itemBuilder: (_, item, _) => _row(item),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
