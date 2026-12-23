import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zslx_flutter/features/home/home_zone.dart';
import 'package:zslx_flutter/widgets/network_image.dart';

void main() {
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
}
