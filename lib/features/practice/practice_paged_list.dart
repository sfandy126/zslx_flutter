import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/refresh_list_view.dart';

typedef _Item = Map<String, dynamic>;

String practiceDate(String raw) {
  final time = DateTime.tryParse(raw)?.toLocal();
  if (time == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.month}月${time.day}日 ${two(time.hour)}:${two(time.minute)}';
}

/// 固定题目统计和操作区，仅滚动下方题目列表。
class PracticePagedList extends StatefulWidget {
  const PracticePagedList({
    super.key,
    required this.title,
    required this.command,
    required this.emptyText,
    required this.header,
    required this.row,
    this.params = const {},
  });

  final String title, emptyText;
  final MDCmd command;
  final Map<String, dynamic> params;
  final Widget Function(int total, VoidCallback refresh) header;
  final Widget Function(Map<String, dynamic> item, VoidCallback refresh) row;

  @override
  State<PracticePagedList> createState() => _PracticePagedListState();
}

class _PracticePagedListState extends State<PracticePagedList> {
  static const _pageSize = 30;
  static const _caption = TextStyle(
    color: AppColors.practiceMuted,
    fontSize: 12,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );
  static const _divider = Divider(height: 1, color: AppColors.liveCardBorder);
  int _revision = 0;
  int? _total;
  bool _loginRequired = false;

  void _refresh() {
    if (mounted) setState(() => _revision++);
  }

  Future<RefreshResult<_Item>> _load(int page) async {
    final revision = _revision;
    final result = await MDPost.sendApiSession(
      cmd: widget.command,
      params: {...widget.params, 'page': page, 'page_size': _pageSize},
    );
    if (!mounted || revision != _revision) return RefreshResult.failed(null);
    if (result.state == ResultState.outed) {
      setState(() {
        _total = null;
        _loginRequired = true;
      });
      return RefreshResult.notLoggedIn(result.msg);
    }
    if (!result.isSuccess) return RefreshResult.failed(result.msg);
    final data = result.data;
    if (data == null || data['items'] is! List) {
      return RefreshResult.failed('列表数据异常');
    }
    final items = (data['items'] as List).whereType<_Item>().toList();
    final loaded = (page - 1) * _pageSize + items.length;
    final total = data.mdIntOr('total', loaded);
    if (_total != total || _loginRequired) {
      setState(() {
        _total = total;
        _loginRequired = false;
      });
    }
    if (data.mdIntOr('page', page) != page) {
      return RefreshResult.success([], noMore: true);
    }
    return RefreshResult.success(
      items,
      noMore: items.isEmpty || loaded >= total,
    );
  }

  Widget _empty(BuildContext context) => Column(
    children: [
      const SizedBox(height: 36),
      const Icon(
        Icons.description_outlined,
        size: 36,
        color: AppColors.practiceMuted,
      ),
      const SizedBox(height: 10),
      Text(widget.emptyText, style: _caption),
      OutlinedButton(
        onPressed: () => AppRouter.pop(context),
        child: const Text('去刷题'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.blueWhite,
    appBar: MDAppBar(
      title: widget.title,
      centerTitle: false,
      titleColor: AppColors.practiceInk,
      titleFontWeight: FontWeight.w700,
      backgroundColor: AppColors.blueWhite,
    ),
    body: SafeArea(
      child: Theme(
        data: Theme.of(context).copyWith(
          splashFactory: NoSplash.splashFactory,
          highlightColor: AppColors.transparent,
        ),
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
              if (_total case final total?) ...[
                widget.header(total, _refresh),
                _divider,
              ],
              Expanded(
                child: RefreshListView<_Item>(
                  key: ValueKey(_revision),
                  padding: const EdgeInsets.only(bottom: 16),
                  onData: _load,
                  showDividers: true,
                  dividerIndent: 0,
                  dividerColor: AppColors.liveCardBorder,
                  onLogin: () async {
                    await AppRouter.pushNamed(context, RouterNames.login);
                    _refresh();
                  },
                  emptyBuilder: _loginRequired ? null : _empty,
                  itemBuilder: (_, item, _) => widget.row(item, _refresh),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
