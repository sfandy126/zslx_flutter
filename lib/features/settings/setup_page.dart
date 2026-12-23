import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/dialog.dart';
import '../cache/download_network_policy.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  late final SetupViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = SetupViewModel();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final cupertinoSwitch =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final trackSize = cupertinoSwitch ? const Size(51, 31) : const Size(52, 32);
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, child) {
        final items = _viewModel.items;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: const MDAppBar(title: '设置'),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(top: 16),
              children: [
                for (var i = 0; i < items.length; i++)
                  _ListCell(
                    item: items[i],
                    isFirst: i == 0,
                    isLast: false,
                    onTap: () => _handleTap(items[i]),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Material(
                    color: AppColors.white,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '允许网络网络下载视频',
                              style: TextStyle(
                                color: AppColors.title,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.diagonal3Values(
                              42 / trackSize.width,
                              24 / trackSize.height,
                              1,
                            ),
                            transformHitTests: false,
                            child: Switch.adaptive(
                              value: _viewModel.allowCellular,
                              activeTrackColor: AppColors.theme,
                              onChanged: _viewModel.setAllowCellular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_viewModel.isLoggedIn) _OutCell(onTap: _handleLogout),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleTap(SetupItem item) {
    switch (item.type) {
      case .info:
        AppRouter.pushNamed(context, RouterNames.info);
      case .version:
        _viewModel.openAppStore();
      case .account:
        AppRouter.pushNamed(context, RouterNames.safe);
      case .about:
        AppRouter.pushNamed(context, RouterNames.about);
      case .cache:
        _viewModel.clearAllCache();
    }
  }

  Future<void> _handleLogout() async {
    if (!_viewModel.isLoggedIn) return;
    final confirmed = await MDDialog.show(
      context,
      content: '退出后将不能查看订单，确定退出吗？',
    );
    if (!confirmed || !mounted) return;
    final success = await _viewModel.logout();
    if (!mounted || !success) return;
    AppRouter.pop(context, true);
  }
}

enum SetupType {
  version('当前版本'),
  info('个人信息'),
  account('账号安全'),
  about('关于我们'),
  cache('清除缓存');

  const SetupType(this.title);

  final String title;
}

class SetupItem {
  const SetupItem(this.type, {this.subtitle});

  final SetupType type;
  final String? subtitle;
}

class SetupViewModel extends ChangeNotifier {
  SetupViewModel() {
    MDUser.defualt.addListener(_handleUserChanged);
    DownloadNetworkPolicy.instance.addListener(_handleUserChanged);
    _loadDownloadSettings();
  }

  bool get allowCellular => DownloadNetworkPolicy.instance.allowed;
  Future<void> _loadDownloadSettings() async {
    try {
      await DownloadNetworkPolicy.instance.load();
    } catch (_) {
      MDTotast.error('下载设置加载失败');
    }
  }

  Future<void> setAllowCellular(bool value) async {
    try {
      await DownloadNetworkPolicy.instance.setAllowed(value);
    } catch (_) {
      MDTotast.error('下载设置保存失败');
    }
  }

  MDUser get user => MDUser.defualt;

  bool get isLoggedIn => user.islogined;

  /// 未登录时隐藏个人信息与账号安全
  List<SetupItem> get items {
    final info = AppConfig.packageInfo;
    return [
      SetupItem(.version, subtitle: '${info.version}(${info.buildNumber})'),
      if (isLoggedIn) ...[const SetupItem(.info), const SetupItem(.account)],
      const SetupItem(.about),
      const SetupItem(.cache),
    ];
  }

  Future<bool> logout() async {
    MDTotast.showLoading();
    final result = await MDPost.sendApiSession(cmd: .cmdLogout);
    MDTotast.hideLoading();
    if (result.isSuccess) {
      MDTotast.success(result.msg ?? '退出成功');
      await user.logout();
      return true;
    }

    MDTotast.error(result.msg ?? '退出失败，请稍后重试');
    return false;
  }

  Future<void> openAppStore() async {
    if (!Platform.isIOS) return;
    final url = Uri.parse(MDEnv.urlAppstore);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: .externalApplication);
    }
  }

  /// 清除图片缓存、WebView 缓存与 Cookie、临时目录文件
  Future<void> clearAllCache() async {
    MDTotast.showLoading('清除中...');
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    try {
      final controller = WebViewController();
      await controller.clearCache();
      await controller.clearLocalStorage();
      await WebViewCookieManager().clearCookies();
    } catch (error) {
      Utils.log('SetupViewModel clear web cache error: $error');
    }
    try {
      final directory = await getTemporaryDirectory();
      if (directory.existsSync()) {
        for (final entity in directory.listSync()) {
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {
            // 系统占用的文件删除失败时忽略
          }
        }
      }
    } catch (error) {
      Utils.log('SetupViewModel clear temp directory error: $error');
    }
    MDTotast.hideLoading();
    MDTotast.success('清除完成');
  }

  void _handleUserChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    MDUser.defualt.removeListener(_handleUserChanged);
    DownloadNetworkPolicy.instance.removeListener(_handleUserChanged);
    super.dispose();
  }
}

class _ListCell extends StatelessWidget {
  const _ListCell({
    required this.item,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final SetupItem item;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  static const _radius = Radius.circular(12);

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.vertical(
      top: isFirst ? _radius : Radius.zero,
      bottom: isLast ? _radius : Radius.zero,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: AppColors.white,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.type.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.title,
                      fontSize: 14,
                      fontWeight: .w500,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                if (item.subtitle?.isNotEmpty ?? false) ...[
                  Text(
                    item.subtitle!,
                    style: TextStyle(
                      color: AppColors.content,
                      fontSize: 13,
                      fontWeight: .w400,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Assets.images.public.arrowRight.svg(width: 12, height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutCell extends StatelessWidget {
  const _OutCell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Material(
        color: AppColors.white,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '退出登录',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.title,
                fontSize: 14,
                fontWeight: .w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
