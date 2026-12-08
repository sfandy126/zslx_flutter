import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';

import '../../router/app_router.dart';
import '../../services/bjy_server.dart';
import '../../utils/utils.dart';
import '../../widgets/page_background.dart';
import 'cache_data.dart';
import 'cache_server.dart';

String cacheTypeTitle(CacheType type) =>
    type == CacheType.playback ? '直播回放' : '录播视频';
String cacheCourseKey(CacheData data) => data.courseKey;
String cacheSize(int bytes) {
  if (bytes <= 0) return '大小未知';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

Future<void> cacheAction(Future<void> Function() action) async {
  try {
    await action();
  } catch (error) {
    Utils.log('Cache action failed: $error');
    MDTotast.error('操作失败，请稍后重试');
  }
}

Future<void> playCached(BuildContext context, CacheData data) async {
  await cacheAction(() async {
    if (data.userId == null || data.userId != CacheServer.instance.userId) {
      throw StateError('缓存不属于当前账号');
    }
    if (data.cacheType == CacheType.playback) {
      final room = data.bjyIdentifier;
      if (room == null || room.isEmpty) throw StateError('回放缓存不存在');
      BjyServer.playLocalPlayback(room);
    } else {
      final path = data.localPath;
      if (path == null || !await File(path).exists()) {
        MDTotast.error('缓存文件不存在');
        return;
      }
      if (!context.mounted || data.userId != CacheServer.instance.userId) {
        return;
      }
      await AppRouter.pushNamed<void>(
        context,
        RouterNames.video,
        queryParameters: {
          'url': path,
          'title': data.name,
          'courseTitle': data.courseName ?? '',
          'cover': data.cover ?? '',
          'courseId': data.courseId ?? '',
          'courseType': data.courseType ?? '',
          'sectionId': data.id,
          'sectionType': data.type,
          'sectionCourseId': data.sectionCourseId ?? data.courseId ?? '',
        },
      );
    }
  });
}

class CacheScaffold extends StatefulWidget {
  const CacheScaffold({required this.title, required this.builder, super.key});
  final String title;
  final Widget Function(BuildContext, CacheServer) builder;
  @override
  State<CacheScaffold> createState() => _CacheScaffoldState();
}

class _CacheScaffoldState extends State<CacheScaffold> {
  bool _ready = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _ready = CacheServer.instance.initialized;
    if (!_ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load() async {
    MDTotast.showLoading();
    try {
      await CacheServer.instance.initialize();
      if (mounted) {
        setState(() {
          _ready = true;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = '缓存记录加载失败');
    } finally {
      MDTotast.hideLoading();
    }
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: CacheServer.instance,
    child: MDPageBackground(
      child: Scaffold(
        backgroundColor: AppColors.transparent,
        appBar: MDAppBar(
          title: widget.title,
          centerTitle: false,
          backgroundColor: AppColors.transparent,
        ),
        body: _error != null
            ? Center(
                child: TextButton(
                  onPressed: _load,
                  child: Text('$_error，点击重试'),
                ),
              )
            : !_ready
            ? const SizedBox.shrink()
            : Consumer<CacheServer>(
                builder: (context, server, _) =>
                    widget.builder(context, server),
              ),
      ),
    ),
  );
}

class CacheEmpty extends StatelessWidget {
  const CacheEmpty(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        text,
        style: TextStyle(color: AppColors.content, fontSize: 14),
      ),
    ),
  );
}

class CacheDeleteRow extends StatelessWidget {
  const CacheDeleteRow({
    required this.id,
    required this.onDelete,
    required this.child,
    super.key,
  });
  final String id;
  final Future<void> Function() onDelete;
  final Widget child;
  @override
  Widget build(BuildContext context) => Slidable(
    key: ValueKey(id),
    endActionPane: ActionPane(
      motion: const DrawerMotion(),
      extentRatio: .23,
      children: [
        SlidableAction(
          onPressed: (_) => cacheAction(onDelete),
          backgroundColor: AppColors.red,
          foregroundColor: AppColors.white,
          icon: Icons.delete_outline,
          label: '删除',
        ),
      ],
    ),
    child: child,
  );
}

class CacheCourseCard extends StatelessWidget {
  const CacheCourseCard({
    required this.data,
    required this.subtitle,
    this.onTap,
    this.fullTitle = false,
    this.status,
    super.key,
  });
  final CacheData data;
  final String subtitle;
  final VoidCallback? onTap;
  final bool fullTitle;
  final String? status;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: AppColors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              MDNetImage(
                imageUrl: data.cover ?? '',
                width: 112,
                height: 72,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.courseName?.isNotEmpty == true
                          ? data.courseName!
                          : '课程',
                      maxLines: fullTitle ? null : 1,
                      overflow: fullTitle
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.title,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.content, fontSize: 12),
                    ),
                    if (status != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        status!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.theme, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: AppColors.content, size: 20),
            ],
          ),
        ),
      ),
    ),
  );
}
