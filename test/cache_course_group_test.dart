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
  testWidgets('跨章节和来源课程汇总已下载视频，旧任务补齐归属后保持标识和图标对齐', (tester) async {
    CacheData video(
      String id,
      String source,
      String chapter, {
      String course = 'root',
      bool complete = true,
    }) => CacheData(
      userId: 'fixture',
      cacheType: CacheType.playback,
      courseId: course,
      courseType: 'course',
      sectionCourseId: source,
      courseName: '完整课程',
      cover: 'same-cover',
      id: id,
      type: 'zb',
      name: '视频$id',
      chaptId: chapter,
      chaptName: '章节$chapter',
      bjyIdentifier: complete ? 'room$id' : null,
    );
    final first = video('1', 'source1', '1');
    final second = video('2', 'source2', '2');
    final legacy = CacheData(
      userId: 'fixture',
      cacheType: CacheType.playback,
      courseId: 'source3',
      courseType: 'zb',
      courseName: '完整课程',
      id: '3',
      type: 'zb',
      name: '视频3',
      bjyIdentifier: 'room3',
    );
    final other = video('5', 'source5', '1', course: 'other');
    final pending = video('4', 'source4', '4', complete: false);
    SharedPreferences.setMockInitialValues({
      'course_video_caches_v2_fixture': jsonEncode({
        for (final data in [first, second, legacy, other, pending])
          data.prid: {'data': data.toJson(), 'complete': data != pending},
      }),
    });
    final server = CacheServer.instance;
    await server.bindUser('fixture');
    final corrected = video('3', 'source3', '3');
    expect(corrected.prid, legacy.prid);
    await server.updateCourseMetadata([corrected]);
    expect(server.record(legacy.prid)!.bjyIdentifier, 'room3');
    expect(server.completedCourses(CacheType.playback).length, 2);
    expect(
      server.completedCourse(CacheType.playback, 'root', 'course').length,
      3,
    );
    expect(server.completedCourse(CacheType.video, 'root', 'course'), isEmpty);
    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: const CacheSetsPage(type: CacheType.playback),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('共3个视频'), findsOneWidget);
    expect(find.text('共1个视频'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: const CacheEndPage(
          type: CacheType.playback,
          courseId: 'root',
          courseType: 'course',
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final id in ['1', '2', '3']) {
      expect(find.text('章节$id'), findsOneWidget);
      expect(find.text('视频$id'), findsOneWidget);
    }
    expect(find.text('视频4'), findsNothing);
    expect(find.text('视频5'), findsNothing);
    expect(
      tester.getCenter(find.byIcon(Icons.expand_less).first).dx,
      tester.getCenter(find.byIcon(Icons.play_circle_outline).first).dx,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
