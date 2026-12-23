import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zslx_flutter/features/home/home_zone.dart';
import 'package:zslx_flutter/router/app_router.dart';
import 'package:zslx_flutter/widgets/refresh_header.dart';

List<ZoneData> _items(int count) => List.generate(
  count,
  (index) => ZoneData(title: '入口$index', actionType: 'courseList'),
);

void main() {
  test('菜单解析及 actionType 转换', () {
    final item = ZoneData.fromJson({
      'id': 12,
      'title': '笔试课',
      'action_type': 'course_list',
      'type': 'bs',
    });
    expect(item.id, '12');
    expect(item.routeName, RouterNames.courseList);
    expect(
      const ZoneData(title: '资讯', actionType: 'article_detail').routeName,
      RouterNames.articleDetail,
    );
    expect(
      const ZoneData(title: '网页', actionType: 'web').routeName,
      RouterNames.web,
    );
    expect(
      const ZoneData(title: '未知', actionType: 'unknown').routeName,
      isNull,
    );
  });

  test('ZoneData 字段全部可省略，菜单严格读取 columns 和 list', () {
    const empty = ZoneData();
    expect([
      empty.id,
      empty.title,
      empty.icon_url,
      empty.actionType,
      empty.type,
      empty.url,
      empty.wxId,
      empty.wxPath,
    ], everyElement(isNull));
    expect(ZoneData.fromJson({}).routeName, isNull);
    final menu = HomeZoneMenu.fromJson({
      'columns': '4',
      'list': [
        {},
        {'title': '入口'},
        null,
      ],
    });
    expect(menu.columns, 4);
    expect(menu.items.length, 2);
    expect(menu.items.first.icon_url, isNull);
    expect(menu.items.last.title, '入口');
    expect(HomeZoneMenu.fromJson({'columns': 0}).columns, 5);
    expect(HomeZoneMenu.fromJson({'columns': -1}).columns, 5);
    expect(HomeZoneMenu.fromJson(null).items, isEmpty);
    expect(
      HomeZoneMenu.fromJson([
        {'title': '不能读取旧列表结构'},
      ]).items,
      isEmpty,
    );
  });

  testWidgets('金刚区右滑不触发首页刷新，横向翻页和纵向下拉仍可用', (tester) async {
    final controller = RefreshController();
    addTearDown(controller.dispose);
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MDRefreshHeader(
            controller: controller,
            onRefresh: () async {
              refreshes++;
              controller.finishRefresh(RefreshCompletion.success);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [HomeZone(items: _items(11))],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final zone = find.byType(PageView);
    await tester.drag(zone, const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(refreshes, 0);
    await tester.drag(zone, const Offset(-750, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PageView>(zone).controller!.page, 1);
    await tester.drag(zone, const Offset(750, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PageView>(zone).controller!.page, 0);
    expect(refreshes, 0);
    await tester.drag(zone, const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(refreshes, 1);
  });

  testWidgets('按接口列数计算两行分页，列数改变后重置页码', (tester) async {
    final items = [const ZoneData(), ..._items(8)];
    Future<void> show(int columns) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeZone(items: items, columns: columns),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(4);
    final grid = tester.widget<GridView>(find.byType(GridView).first);
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      4,
    );
    expect(grid.childrenDelegate.estimatedChildCount, 8);
    expect(find.byKey(const ValueKey('home-zone-dot-1')), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-750, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    await show(3);
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 0);
    expect(
      tester
          .widget<GridView>(find.byType(GridView).first)
          .childrenDelegate
          .estimatedChildCount,
      6,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('10个入口一页，11个入口两页，滑动更新圆点且数据减少不越界', (tester) async {
    Future<void> show(int count) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HomeZone(items: _items(count))),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(10);
    expect(find.byKey(const ValueKey('home-zone-dot-0')), findsNothing);
    expect(
      tester
          .widget<GridView>(find.byType(GridView))
          .childrenDelegate
          .estimatedChildCount,
      10,
    );
    await show(11);
    expect(find.byKey(const ValueKey('home-zone-dot-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-zone-dot-1')), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-750, 0));
    await tester.pumpAndSettle();
    final dot = tester.widget<Container>(
      find.byKey(const ValueKey('home-zone-dot-1')),
    );
    final firstDot = tester.widget<Container>(
      find.byKey(const ValueKey('home-zone-dot-0')),
    );
    expect(
      (dot.decoration as BoxDecoration).color,
      isNot((firstDot.decoration as BoxDecoration).color),
    );
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    await show(5);
    expect(find.byKey(const ValueKey('home-zone-dot-0')), findsNothing);
    expect(tester.takeException(), isNull);
    await show(0);
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('点击入口通过命名路由传递课程类型', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(
            body: HomeZone(
              items: [
                ZoneData(title: '笔试课', actionType: 'courseList', type: 'bs'),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/courses',
          name: RouterNames.courseList.routeName,
          builder: (context, state) =>
              Scaffold(body: Text('分类：${state.uri.queryParameters['type']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('笔试课'));
    await tester.pumpAndSettle();
    expect(find.text('分类：bs'), findsOneWidget);
  });
}
