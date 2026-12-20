import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:zslx_flutter/features/cache/download_network_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/features/cache/cache_data.dart';
import 'package:zslx_flutter/features/cache/cache_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('启动或恢复第 4 条时暂停最早进入下载中的条目', () async {
    const userId = 'download-queue';
    final videos = List.generate(
      4,
      (index) => CacheData(
        userId: userId,
        cacheType: CacheType.video,
        id: '$index',
        type: 'video',
        name: '视频 $index',
        url: 'https://example.invalid/video.mp4',
      ),
    );
    final fourth = videos.last;
    SharedPreferences.setMockInitialValues({
      'course_video_caches_v2_$userId': jsonEncode({
        fourth.prid: {'data': fourth.toJson(), 'state': 'paused'},
      }),
    });

    final directory = await Directory.systemTemp.createTemp();
    final supportPath = Completer<String>();
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathChannel, (_) => supportPath.future);
    addTearDown(() async {
      messenger.setMockMethodCallHandler(pathChannel, null);
      await directory.delete(recursive: true);
    });

    final server = CacheServer.forTesting(
      queryTasks: (_) async => [],
      pauseTask: (_) async => true,
      networkPolicy: DownloadNetworkPolicy(
        network: () async => [ConnectivityResult.wifi],
      ),
    );
    await server.bindUser(userId);
    final ids = videos.map((video) => video.prid).toList();
    List<String> downloading() =>
        ids.where((id) => server.state(id) == CacheState.downloading).toList();
    final firstThreeActive = Completer<void>();
    final fourthActive = Completer<void>();
    server.addListener(() {
      final active = downloading();
      expect(active.length, lessThanOrEqualTo(3));
      if (active.length == 3 &&
          active.contains(ids.first) &&
          !firstThreeActive.isCompleted) {
        firstThreeActive.complete();
      }
      if (active.contains(fourth.prid) && !fourthActive.isCompleted) {
        fourthActive.complete();
      }
    });

    final downloads = videos.take(3).map(server.download).toList();
    await firstThreeActive.future;
    downloads.add(server.resume(fourth.prid));
    await fourthActive.future;
    expect(downloading(), ids.skip(1).toList());
    expect(server.state(ids.first), CacheState.waiting);

    await server.resume(ids.first);
    expect(downloading(), [ids[0], ids[2], ids[3]]);
    expect(server.state(ids[1]), CacheState.waiting);

    final deletions = ids.map(server.delete).toList();
    supportPath.complete(directory.path);
    await Future.wait(deletions);
    await Future.wait(downloads);
    server.dispose();
  });

  test('下载失败后自动补位，跳过手动暂停的条目', () async {
    const userId = 'automatic-download-queue';
    final videos = List.generate(
      5,
      (index) => CacheData(
        userId: userId,
        cacheType: CacheType.video,
        id: '$index',
        type: 'video',
        name: '视频 $index',
        url: 'https://example.invalid/video.mp4',
      ),
    );
    SharedPreferences.setMockInitialValues({});
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final firstRequest = Completer<String>();
    final remainingRequests = Completer<String>();
    final firstRequested = Completer<void>();
    messenger.setMockMethodCallHandler(pathChannel, (_) {
      if (firstRequested.isCompleted) return remainingRequests.future;
      firstRequested.complete();
      return firstRequest.future;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pathChannel, null));

    final server = CacheServer.forTesting(
      queryTasks: (_) async => [],
      pauseTask: (_) async => true,
      networkPolicy: DownloadNetworkPolicy(
        network: () async => [ConnectivityResult.wifi],
      ),
    );
    await server.bindUser(userId);
    final ids = videos.map((video) => video.prid).toList();
    final queued = Completer<void>();
    final promoted = Completer<void>();
    server.addListener(() {
      final active = ids.where(
        (id) => server.state(id) == CacheState.downloading,
      );
      expect(active.length, lessThanOrEqualTo(3));
      if (server.state(ids.last) == CacheState.waiting && !queued.isCompleted) {
        queued.complete();
      }
      if (active.contains(ids.last) && !promoted.isCompleted) {
        promoted.complete();
      }
    });

    final firstDownload = server.download(videos.first);
    await firstRequested.future;
    final otherDownloads = videos.skip(1).map(server.download).toList();
    await queued.future;
    expect(ids.take(3).map(server.state), everyElement(CacheState.downloading));
    expect(server.state(ids[3]), CacheState.waiting);

    await server.pause(ids[3]);
    firstRequest.completeError(
      PlatformException(code: 'test-download-failure'),
    );
    await promoted.future;
    expect(server.state(ids.first), CacheState.failed);
    expect(server.state(ids[3]), CacheState.paused);
    expect(server.state(ids.last), CacheState.downloading);

    final directory = await Directory.systemTemp.createTemp();
    addTearDown(() => directory.delete(recursive: true));
    final deletions = ids.map(server.delete).toList();
    remainingRequests.complete(directory.path);
    await Future.wait(deletions);
    await Future.wait([firstDownload, ...otherDownloads]);
    server.dispose();
  });
}
