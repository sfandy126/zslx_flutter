import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/features/cache/cache_data.dart';
import 'package:zslx_flutter/features/cache/cache_server.dart';
import 'package:zslx_flutter/features/cache/cache_sets_page.dart';
import 'package:zslx_flutter/features/cache/cache_end_page.dart';

void main() {
  testWidgets('旧缓存只按课程id和类型分组，同名同封面不会误合并', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    CacheData old(String id, String chapter, {bool done = true}) => CacheData(
      userId: 'legacy-user',
      cacheType: CacheType.playback,
      courseId: 'old-source-$chapter',
      courseType: 'zb',
      courseName: '同一门课程',
      cover: 'same-cover',
      chaptId: chapter,
      chaptName: '章节$chapter',
      id: id,
      type: 'zb',
      name: '视频$id',
      bjyIdentifier: done ? 'room$id' : null,
    );
    final first = old('1', '1');
    final second = old('2', '2');
    final third = old('3', '2');
    final pending = old('4', '3', done: false);
    final different = CacheData(
      userId: 'legacy-user',
      cacheType: CacheType.playback,
      courseId: 'other',
      courseType: 'zb',
      courseName: '同一门课程',
      cover: 'same-cover',
      id: '5',
      type: 'zb',
      name: '视频5',
      bjyIdentifier: 'room5',
    );
    final differentType = CacheData(
      userId: 'legacy-user',
      cacheType: CacheType.playback,
      courseId: first.courseId,
      courseType: 'other-type',
      courseName: '同一门课程',
      cover: 'same-cover',
      id: '6',
      type: 'other-type',
      name: '视频6',
      bjyIdentifier: 'room6',
    );
    SharedPreferences.setMockInitialValues({
      'course_video_caches_v2_legacy-user': jsonEncode({
        for (final data in [
          first,
          second,
          third,
          pending,
          different,
          differentType,
        ])
          data.prid: {'data': data.toJson(), 'complete': data != pending},
      }),
    });
    final server = CacheServer.instance;
    await server.bindUser('legacy-user');
    expect(server.completedCourses(CacheType.playback).length, 4);
    expect(
      server.completedCourse(CacheType.playback, first.courseId!, 'zb').length,
      1,
    );
    expect(
      server.completedCourse(CacheType.playback, second.courseId!, 'zb').length,
      2,
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: const CacheSetsPage(type: CacheType.playback),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('共2个视频'), findsOneWidget);
    expect(find.text('共1个视频'), findsNWidgets(3));
    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: CacheEndPage(
          type: CacheType.playback,
          courseId: second.courseId!,
          courseType: 'zb',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('章节1'), findsNothing);
    expect(find.text('视频1'), findsNothing);
    expect(find.text('视频6'), findsNothing);
    expect(find.text('章节2'), findsOneWidget);
    for (final name in ['视频2', '视频3']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('视频4'), findsNothing);
    expect(find.text('视频5'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
