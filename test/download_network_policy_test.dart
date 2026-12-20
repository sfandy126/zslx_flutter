import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zslx_flutter/features/cache/download_network_policy.dart';
import 'package:zslx_flutter/features/cache/cache_data.dart';
import 'package:zslx_flutter/features/cache/cache_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('蜂窝网络默认禁止自动下载，取消恢复不改变设置', () async {
    final policy = DownloadNetworkPolicy(
      network: () async => [ConnectivityResult.mobile],
    );
    expect(await policy.mayDownload(), isFalse);
    var asked = false;
    expect(
      await policy.mayDownload(
        confirm: () async {
          asked = true;
          return false;
        },
      ),
      isFalse,
    );
    expect(asked, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'allow_cellular_download_key',
      ),
      isNot(true),
    );
    policy.dispose();
  });

  test('确认继续后保存开关，后续自动或手动下载均无需再确认', () async {
    final policy = DownloadNetworkPolicy(
      network: () async => [ConnectivityResult.mobile],
    );
    expect(await policy.mayDownload(confirm: () async => true), isTrue);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'allow_cellular_download_key',
      ),
      isTrue,
    );
    expect(await policy.mayDownload(), isTrue);
    expect(
      await policy.mayDownload(confirm: () async => throw StateError('不应再次弹窗')),
      isTrue,
    );
    await policy.setAllowed(false);
    expect(await policy.mayDownload(), isFalse);
    policy.dispose();
  });

  test('WiFi 和有线网络不要求蜂窝授权，无网络时不开始下载', () async {
    for (final network in [
      ConnectivityResult.wifi,
      ConnectivityResult.ethernet,
    ]) {
      final policy = DownloadNetworkPolicy(network: () async => [network]);
      expect(
        await policy.mayDownload(confirm: () async => throw StateError('不应弹窗')),
        isTrue,
      );
      policy.dispose();
    }
    final offline = DownloadNetworkPolicy(
      network: () async => [ConnectivityResult.none],
    );
    expect(await offline.mayDownload(), isFalse);
    offline.dispose();
  });

  test('设置重新加载后保持用户选择', () async {
    final first = DownloadNetworkPolicy();
    await first.setAllowed(true);
    final second = DownloadNetworkPolicy();
    await second.load();
    expect(second.allowed, isTrue);
    await first.setAllowed(false);
    await second.load();
    expect(second.allowed, isFalse);
    first.dispose();
    second.dispose();
  });
  test('蜂窝网络关闭授权时，新增任务保存为暂停且不启动下载，恢复未确认仍暂停', () async {
    final policy = DownloadNetworkPolicy(
      network: () async => [ConnectivityResult.mobile],
    );
    final server = CacheServer.forTesting(
      queryTasks: (_) async => [],
      pauseTask: (_) async => true,
      networkPolicy: policy,
    );
    await server.bindUser('cellular-test');
    final data = CacheData(
      cacheType: CacheType.video,
      courseId: '1',
      courseType: 'lb',
      id: '2',
      type: 'lb',
      name: '测试节',
      url: 'https://example.com/video.mp4',
    );
    await server.download(data);
    expect(server.state(data.prid), CacheState.paused);
    expect(server.record(data.prid)!.userId, 'cellular-test');
    expect(server.records(CacheType.video, completed: false).length, 1);
    await server.resume(data.prid);
    expect(server.state(data.prid), CacheState.paused);
    policy.dispose();
  });
}
