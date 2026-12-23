import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zslx_flutter/features/home/home_zone.dart';
import 'package:zslx_flutter/widgets/network_image.dart';

void main() {
  test('菜单读取 max_lines，缺失或异常时保持两行', () {
    expect(HomeZoneMenu.fromJson({}).maxLines, 2);
    for (final value in [1, '1', 2, '3', 4, '12']) {
      expect(
        HomeZoneMenu.fromJson({'max_lines': value}).maxLines,
        int.parse('$value'),
      );
    }
    for (final value in [null, 0, -1, '0', 1.5, 'invalid']) {
      expect(HomeZoneMenu.fromJson({'max_lines': value}).maxLines, 2);
    }
  });

  testWidgets('金刚区两行紧凑排列，窄屏放大文字时仍可翻页', (tester) async {
    Future<void> show(double width, int count, double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: SizedBox(
                width: width,
                child: HomeZone(
                  items: List.generate(
                    count,
                    (i) => ZoneData(title: i == 0 ? '公开课' : '学习资料'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(358, 10, 1);
    final icons = find.byType(MDNetImage);
    final first = tester.getRect(icons.first);
    expect(first.top, 10);
    expect(tester.getTopLeft(find.text('公开课')).dy - first.bottom, 2);
    expect(tester.getTopLeft(icons.at(5)).dy - first.top, 76);
    expect(tester.getSize(find.byType(HomeZone)).height, 166);
    await show(288, 11, 1.5);
    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('单行模式每页一行，切换回双行后重置分页', (tester) async {
    final items = List.generate(11, (i) => ZoneData(title: '学习资料入口$i'));
    Future<void> show(int? lines) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 358,
              child: HomeZone(items: items, maxLines: lines),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(null);
    expect(tester.widget<Text>(find.text('学习资料入口0')).maxLines, 2);
    await show(1);
    final label = tester.widget<Text>(find.text('学习资料入口0'));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);
    expect(tester.getSize(find.byType(PageView)).height, 61);
    expect(find.byKey(const ValueKey('home-zone-dot-2')), findsOneWidget);
    for (final index in [5, 10]) {
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('学习资料入口$index').hitTestable(), findsOneWidget);
    }
    await show(2);
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 0);
    expect(find.byKey(const ValueKey('home-zone-dot-2')), findsNothing);
    expect(tester.widget<Text>(find.text('学习资料入口0')).maxLines, 2);
    expect(find.text('学习资料入口9').hitTestable(), findsOneWidget);
  });

  testWidgets('多行配置按列数分页，入口不足时不预留空行', (tester) async {
    Future<void> show(int lines, int count) async {
      final menu = HomeZoneMenu.fromJson({
        'max_lines': '$lines',
        'columns': 4,
        'list': List.generate(count, (i) => {'title': '入口$i'}),
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 358,
              child: HomeZone(
                items: menu.items,
                columns: menu.columns,
                maxLines: menu.maxLines,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final pages = find.byType(PageView);
    await show(3, 13);
    expect(tester.getSize(pages).height, 76 * 3);
    expect(tester.widget<Text>(find.text('入口0')).maxLines, 2);
    expect(find.text('入口11').hitTestable(), findsOneWidget);
    await tester.drag(pages, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('入口12').hitTestable(), findsOneWidget);
    await show(4, 13);
    expect(tester.getSize(pages).height, 76 * 4);
    expect(find.byKey(const ValueKey('home-zone-dot-0')), findsNothing);
    await show(10, 6);
    expect(tester.getSize(pages).height, 76 * 2);
    await show(4, 0);
    expect(pages, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
