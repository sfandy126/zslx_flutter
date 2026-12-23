import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/features/search/search_page.dart';
import 'package:zslx_flutter/router/app_router.dart';
import 'package:zslx_flutter/utils/utils.dart';
import 'package:zslx_flutter/widgets/refresh_list_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: 'test',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await AppConfig.init();
    SharedPreferences.setMockInitialValues({'MDUSER_UID': '42'});
    await MDUser.defualt.init();
  });

  for (final (scope, label, tag) in [
    ('quiz', '题库', '单选题'),
    ('news', '资讯', '公告'),
    ('course', '课程', '公开课'),
  ]) {
    testWidgets('搜索只显示有数据的$label，查看更多后可分页和刷新', (tester) async {
      final requests = <Map<String, dynamic>>[];
      Map<String, dynamic> item(int id) => {
        'result_type': scope,
        'title': scope == 'quiz' && id == 1
            ? "${'长题干' * 60}搜索题库1与搜索"
            : '搜索$label$id',
        if (scope == 'quiz') ...{
          'question_id': id,
          'kind': 'single',
          if (id == 1) 'category_path': '分类 / 搜索',
        } else
          'id': id,
        if (scope == 'news') 'sub_cat_name': '公告',
        if (scope == 'course') ...{'type': 'gk', 'keshi': 1, 'money': '0.00'},
      };
      final mock = InterceptorsWrapper(
        onRequest: (r, h) {
          final p = r.data as Map<String, dynamic>;
          final page = p['page'];
          if (p.containsKey('keywords')) requests.add(p);
          final data = switch (p['scope']) {
            'all' => {
              scope: {
                'total': 11,
                'list': [item(1)],
              },
              if (scope != 'news') 'news': {'total': 0, 'list': []},
            },
            final value when value == scope => {
              'total': 11,
              'list': page == 1
                  ? [for (var i = 1; i <= 10; i++) item(i)]
                  : [item(11)],
              'page_info': {'page': page, 'has_more': page == 1},
            },
            _ => {'list': []},
          };
          h.resolve(
            Response(requestOptions: r, data: {'status': 1, 'data': data}),
          );
        },
      );
      MDPost.session.interceptors.add(mock);
      addTearDown(() => MDPost.session.interceptors.remove(mock));
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SearchPage()),
          GoRoute(
            path: '/practice/session',
            name: RouterNames.practiceSession.routeName,
            builder: (_, state) {
              expect(state.extra, {
                'mode': 'practice',
                'source': 'direct',
                'question_id': '1',
              });
              return const Scaffold(body: Text('单题练习'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(builder: EasyLoading.init(), routerConfig: router),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '搜索');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(requests.single['scope'], 'all');
      expect(requests.single['search_version'].toString(), '2');
      for (final tab in ['题库', '资讯', '课程']) {
        expect(find.text(tab), findsNWidgets(tab == label ? 2 : 1));
      }
      expect(find.text(tag), findsOneWidget);
      void checkHighlights(String text, int count) {
        final span = tester.widget<Text>(find.text(text)).textSpan! as TextSpan;
        expect(
          span.children!.whereType<TextSpan>().where(
            (s) => s.text == '搜索' && s.style?.color == AppColors.theme,
          ),
          hasLength(count),
        );
      }

      if (scope == 'quiz') {
        checkHighlights('…搜索题库1与搜索', 2);
        checkHighlights('分类 / 搜索', 1);
        await tester.tap(find.text('…搜索题库1与搜索'));
        await tester.pumpAndSettle();
        expect(find.text('单题练习'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
      }
      final list = find.byWidgetPredicate((w) => w is RefreshListView);
      expect(tester.widget<RefreshListView>(list).enableLoadMore, isFalse);
      await tester.tap(find.text('查看更多'));
      await tester.pumpAndSettle();
      expect(requests.last['scope'], scope);
      if (scope == 'quiz') checkHighlights('…搜索题库1与搜索', 2);
      expect(tester.widget<RefreshListView>(list).enableLoadMore, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(requests.last['page'], 2);
      expect(find.text('搜索${label}11'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(requests.last['page'], 1);
      expect(find.text('搜索${label}11'), findsNothing);
    });
  }
}
