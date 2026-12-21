import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:zslx_flutter/features/practice/practice_home_page.dart';
import 'package:zslx_flutter/features/practice/practice_session_page.dart';
import 'package:zslx_flutter/features/practice/practice_progress.dart';
import 'package:zslx_flutter/utils/utils.dart';

void main() {
  final requests = <RequestOptions>[];
  bool conflict = false;
  final progress = PracticeProgress(null);
  Map<String, dynamic> question(int i) => {
    'question_id': 'q$i',
    'category_path': '资料分析 / 图表分析',
    'stem': '<p>题目$i <strong>重点</strong></p>',
    'kind': i == 1 ? 'multi' : 'single',
    'available': true,
    'options': [
      {'key': 'A', 'content': '选项甲'},
      {'key': 'B', 'content': '选项乙'},
    ],
  };
  Future<void> mount(
    WidgetTester tester, {
    String mode = 'practice',
    bool home = false,
    bool resume = false,
  }) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    PackageInfo.setMockInitialValues(
      appName: 'test',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await AppConfig.init();
    requests.clear();
    conflict = false;
    progress.study = null;
    progress.finish('s');
    progress.finish('b');
    final mock = InterceptorsWrapper(
      onRequest: (r, h) {
        requests.add(r);
        final p = r.data as Map<String, dynamic>;
        final path = r.uri.path;
        final study = p['mode'] == 'study' || p['session_id'] == 'b';
        final num = p['position'] ?? 1;
        final feedback = {
          'correct': false,
          'keys': ['B'],
          'analysis': '<p>详细解析</p>',
        };
        final first = {
          'session_id': study ? 'b' : 's',
          'revision': 1,
          'title': '资料分析',
          'card': ['pending', 'pending'],
          'position': 1,
          'question': question(1),
        };
        final data = switch (path) {
          '/oq/v1/home' => {
            'page': 1,
            'total': 1,
            'categories': [
              {
                'category_id': '1',
                'name': '资料分析',
                'total': 11,
                'icon_url': ' ',
                'children': [
                  {'category_id': '2', 'name': '图表分析', 'total': 4},
                ],
              },
            ],
          },
          '/oq/v1/sessions/start' => first,
          '/oq/v1/sessions/view' =>
            p['position'] == null
                ? {
                    ...first,
                    'revision': 4,
                    'mode': 'practice',
                    'status': 'active',
                    'position': 2,
                    'question': question(2),
                  }
                : {
                    ...question(num),
                    if (!p.containsKey('revision')) ...{
                      'selected_keys': ['A'],
                      'feedback': feedback,
                    },
                  },
          '/oq/v1/sessions/answer' => {
            'revision': p['revision'] + 1,
            if (!study) ...feedback,
          },
          '/oq/v1/sessions/finish' => {
            'mode': study ? 'study' : 'practice',
            'title': '资料分析',
            'finished_at': '2026-12-20T10:10:00',
            'card': [study ? 'recorded' : 'wrong', 'pending'],
            'accuracy': 0,
            'retry_count': 2,
            'can_retry_wrong': true,
          },
          '/oq/v1/favorites/set' => {'favorite': p['favorite']},
          _ => throw StateError(path),
        };
        h.resolve(
          Response(
            requestOptions: r,
            data: conflict && path.endsWith('/answer')
                ? {'status': -1, 'code': 'REVISION_CONFLICT', 'msg': '版本冲突'}
                : {'status': 1, 'data': data},
          ),
        );
      },
    );
    MDPost.session.interceptors.add(mock);
    addTearDown(() => MDPost.session.interceptors.remove(mock));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: progress,
        child: MaterialApp(
          builder: EasyLoading.init(),
          home: home
              ? const PracticeHomePage()
              : PracticeSessionPage(
                  params: {
                    if (resume) 'session_id': 's',
                    'source': 'category',
                    'category_id': '1',
                    'mode': mode,
                  },
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> clearToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  }

  testWidgets('多选草稿、判分、交卷、回顾和错题重练', (tester) async {
    await mount(tester);
    await tap(tester, '选项甲');
    await tap(tester, '答题卡');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.getBottomLeft(find.byType(BottomSheet)).dy, 720);
    await tap(tester, '2');
    expect(requests.last.data['position'], 2);
    await tap(tester, '上一题');
    await tap(tester, '确认答案');
    expect(requests.last.data['selected_keys'], ['A']);
    expect(find.text('回答错误'), findsOneWidget);
    expect(find.text('正确答案 B'), findsOneWidget);
    expect(find.text('你的答案 A'), findsOneWidget);
    expect(find.text('详细解析'), findsOneWidget);
    await tap(tester, '下一题');
    expect(requests.last.data['revision'], 2);
    await tap(tester, '结束练习');
    await tap(tester, '继续答题');
    await tap(tester, '结束练习');
    await tap(tester, '生成报告');
    expect(find.text('练习报告'), findsOneWidget);
    await tap(tester, '逐题回顾');
    expect(requests.last.data.containsKey('revision'), false);
    expect(find.text('你的答案 A'), findsOneWidget);
    await tap(tester, '返回报告');
    await tap(tester, '重练本次错题');
    expect(requests.last.data['parent_id'], 's');
    expect(requests.last.data['source'], 'retry_wrong');
  });

  testWidgets('背题切换弹窗左对齐，关闭和取消都保留当前模式', (tester) async {
    await mount(tester, mode: 'study');
    await tap(tester, '背题模式');
    final title = find.text('切换到做题模式？');
    final message = find.text('当前背题进度会保留。将单独记录做题进度。');
    expect(tester.getTopLeft(title).dx, tester.getTopLeft(message).dx);
    expect(
      tester.getTopRight(find.byType(FilledButton).last).dx,
      tester.getTopRight(message).dx,
    );
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    await tap(tester, '背题模式');
    await tap(tester, '取消');
    expect(find.text('背题模式'), findsOneWidget);
    expect(requests.length, 1);
  });

  testWidgets('切换到背题，自动切题，背题回顾不泄露解析', (tester) async {
    await mount(tester);
    await tap(tester, '做题模式');
    await tap(tester, '切换到背题');
    expect(requests.last.data['switch_from'], 's');
    expect(requests.last.data.containsKey('source'), false);
    expect(progress.study, true);
    await tap(tester, 'B');
    await tap(tester, 'A');
    await tap(tester, '确认并下一题');
    expect(requests[2].data['selected_keys'], ['A', 'B']);
    expect(requests.last.data['position'], 2);
    expect(requests.last.data['revision'], 2);
    expect(find.text('单选题'), findsOneWidget);
    await tap(tester, '结束背题');
    await tap(tester, '结束背题');
    expect(find.text('背题记录'), findsOneWidget);
    expect(find.text('正确率'), findsNothing);
    await tap(tester, '回顾选择');
    expect(find.text('已记录'), findsOneWidget);
    expect(find.text('详细解析'), findsNothing);
    expect(find.text('正确答案 B'), findsNothing);
    await tap(tester, '返回记录');
    await tap(tester, '再背一次');
    expect(requests.last.data['mode'], 'study');
    expect(requests.last.data['source'], 'retry');
  });

  testWidgets('收藏与版本冲突后同步场次', (tester) async {
    await mount(tester);
    await tap(tester, '收藏');
    await clearToast(tester);
    expect(requests.last.data['favorite'], true);
    expect(find.text('已收藏'), findsOneWidget);
    conflict = true;
    await tap(tester, 'A');
    await tap(tester, '确认答案');
    await clearToast(tester);
    expect(requests.last.uri.path, '/oq/v1/sessions/view');
    expect(requests.last.data.containsKey('position'), false);
    expect(find.text('单选题'), findsOneWidget);
  });

  testWidgets('专项分类字号、二级题数对齐和浅灰色占位图', (tester) async {
    await mount(tester, home: true);
    await tap(tester, '资料分析');
    final parent = find.text('资料分析').last;
    final buttons = find.text('开始做题');
    expect(tester.widget<Text>(parent).style?.fontSize, 15);
    expect(
      tester
          .widget<Text>(buttons.at(buttons.evaluate().length - 2))
          .style
          ?.fontSize,
      12,
    );
    final title = tester.getTopLeft(find.text('图表分析'));
    final count = find.text('0 / 4 题');
    expect(tester.getTopLeft(count).dx, title.dx);
    expect(tester.getTopLeft(count).dy, greaterThan(title.dy));
    expect(tester.getCenter(buttons.last).dy, tester.getCenter(count).dy);
    for (final size in [40.0, 22.0]) {
      final placeholder = find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.child == null &&
            widget.constraints == BoxConstraints.tight(Size.square(size)) &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == AppColors.border,
      );
      expect(placeholder, findsOneWidget);
      if (size == 22) {
        expect(
          tester.getCenter(placeholder).dy,
          closeTo((title.dy + tester.getBottomLeft(count).dy) / 2, 1),
        );
      }
    }
  });

  testWidgets('恢复已有场次并使用最新版本提交单选题', (tester) async {
    await mount(tester, resume: true);
    expect(requests.single.uri.path, '/oq/v1/sessions/view');
    expect(find.text('单选题'), findsOneWidget);
    await tap(tester, '选项乙');
    await tap(tester, '选项甲');
    await tap(tester, '确认答案');
    expect(requests.last.data['revision'], 4);
    expect(requests.last.data['selected_keys'], ['A']);
    expect(find.text('去未答题'), findsOneWidget);
    await tap(tester, '去未答题');
    expect(requests.last.data['position'], 1);
    expect(requests.last.data['revision'], 5);
  });
}
