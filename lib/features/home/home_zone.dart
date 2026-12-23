import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';

class ZoneData {
  const ZoneData({
    this.actionType,
    this.title,
    this.iconUrl,
    this.id,
    this.type,
    this.url,
    this.wxId,
    this.wxPath,
  });
  final String? actionType, title, iconUrl, id, type, url, wxId, wxPath;

  factory ZoneData.fromJson(Map<String, dynamic> json) => ZoneData(
    actionType: json.mdString('action_type'),
    title: json.mdString('title'),
    iconUrl: json.mdString('icon_url'),
    id: json.mdString('id'),
    type: json.mdString('type'),
    url: json.mdString('url'),
    wxId: json.mdString('wx_id'),
    wxPath: json.mdString('wx_path'),
  );

  RouterNames? get routeName {
    final action = (actionType ?? '').trim();
    final normalized = action.replaceAll(RegExp(r'[_\-/]'), '').toLowerCase();
    for (final route in RouterNames.values) {
      if (route.name.toLowerCase() == normalized) return route;
    }
    return null;
  }

  void open(BuildContext context) {
    final route = routeName;
    if (route == null) {
      MDTotast.message('功能已升级，请升级APP至最新版本');
      return;
    }
    AppRouter.pushNamed<void>(
      context,
      route,
      queryParameters: {
        'id': id ?? '',
        'type': type ?? '',
        'courseType': type ?? '',
        'courseId': id ?? '',
        'special': type ?? '',
        'url': url ?? '',
        'title': title ?? '',
      },
      extra: route == RouterNames.web
          ? {'url': url ?? '', 'title': title}
          : null,
    );
  }
}

/// 首页 menu 对象：列数取 columns，入口只取 list。
class HomeZoneMenu {
  const HomeZoneMenu({this.columns = 5, this.items = const []});
  final int columns;
  final List<ZoneData> items;
  factory HomeZoneMenu.fromJson(Object? value) {
    if (value is! Map) return const HomeZoneMenu();
    final columns = int.tryParse(value['columns']?.toString() ?? '');
    final list = value['list'];
    return HomeZoneMenu(
      columns: columns != null && columns > 0 ? columns : 5,
      items: list is List
          ? list
                .whereType<Map>()
                .map(
                  (item) => ZoneData.fromJson(
                    item.map((key, value) => MapEntry(key.toString(), value)),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

/// 按接口配置的列数展示，每页最多两行。
class HomeZone extends StatefulWidget {
  const HomeZone({required this.items, this.columns = 5, super.key});
  final List<ZoneData> items;
  final int columns;

  @override
  State<HomeZone> createState() => _HomeZoneState();
}

class _HomeZoneState extends State<HomeZone> {
  int get _columns => widget.columns > 0 ? widget.columns : 5;
  int get _pageSize => _columns * 2;
  final _controller = PageController();
  int _page = 0;
  int get _pageCount => (widget.items.length + _pageSize - 1) ~/ _pageSize;

  @override
  void didUpdateWidget(covariant HomeZone oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= _pageCount || oldWidget.columns != widget.columns) {
      _page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final rows = widget.items.length > _columns ? 2 : 1;
    const iconSize = 44.0;
    const labelGap = 2.0;
    const fontSize = 12.0;
    const lineHeight = 1.25;
    const maxLines = 2;
    // 单行标题下方的留白也用于容纳换行，避免额外叠加行距。
    final lineExtent =
        (MediaQuery.textScalerOf(context).scale(fontSize) * lineHeight)
            .ceilToDouble();
    final tileHeight = iconSize + labelGap + lineExtent * maxLines;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: tileHeight * rows,
              child: PageView.builder(
                // 横向翻页不继承首页下拉刷新的滚动物理效果。
                scrollBehavior: const MaterialScrollBehavior().copyWith(
                  scrollbars: false,
                  overscroll: false,
                ),
                controller: _controller,
                itemCount: _pageCount,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, page) {
                  final items = widget.items
                      .skip(page * _pageSize)
                      .take(_pageSize)
                      .toList();
                  return GridView.builder(
                    padding: EdgeInsets.zero,
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _columns,
                      mainAxisExtent: tileHeight,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final iconUrl = item.iconUrl ?? '';
                      return InkWell(
                        onTap: () => item.open(context),
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: WidgetStatePropertyAll(
                          AppColors.transparent,
                        ),
                        child: Column(
                          children: [
                            MDNetImage(
                              imageUrl: iconUrl,
                              width: iconSize,
                              height: iconSize,
                            ),
                            const SizedBox(height: labelGap),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Text(
                                item.title ?? '',
                                maxLines: maxLines,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.title,
                                  fontSize: fontSize,
                                  height: lineHeight,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (_pageCount > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _pageCount,
                    (index) => Semantics(
                      label: '第${index + 1}页，共$_pageCount页',
                      selected: index == _page,
                      child: Container(
                        key: ValueKey('home-zone-dot-$index'),
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index == _page
                              ? AppColors.theme
                              : AppColors.grayAAA,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
