import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../router/app_router.dart';
import '../../services/bjy_server.dart';
import '../cache/cache_server.dart';
import '../cache/cache_data.dart';
import '../../utils/utils.dart';
import '../../widgets/page_background.dart';

class CourseCacheArguments {
  const CourseCacheArguments({
    required this.courseId,
    required this.courseType,
    required this.title,
    required this.cover,
    required this.zbcaches,
    required this.lbcaches,
  });
  final String courseId, courseType, title, cover;
  final List<CacheData> zbcaches, lbcaches;
}

class CourseCachePage extends StatefulWidget {
  const CourseCachePage({required this.arguments, super.key});
  final CourseCacheArguments arguments;
  @override
  State<CourseCachePage> createState() => _CourseCachePageState();
}

class _CourseCachePageState extends State<CourseCachePage> {
  bool _live = true;
  bool _ready = false;
  final Set<String> _collapsed = {};
  final Set<String> _resolving = {};
  final _cache = CacheServer.instance;
  CourseCacheArguments get args => widget.arguments;

  @override
  void initState() {
    super.initState();
    _live = args.zbcaches.isNotEmpty;
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _cache.initialize();
      await _cache.updateCourseMetadata([...args.zbcaches, ...args.lbcaches]);
    } catch (_) {
      if (mounted) MDTotast.error('缓存记录加载失败');
    }
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _open(CacheData data) async {
    if (!MDUser.defualt.islogined) {
      AppRouter.pushNamed<void>(context, RouterNames.login);
      return;
    }
    final owner = _cache.userId;
    final id = data.prid;
    if (_resolving.contains(id)) return;
    if (_cache.state(id) == CacheState.completed) {
      final record = _cache.record(id);
      try {
        if (data.cacheType == CacheType.playback) {
          final room = record?.bjyIdentifier;
          if (room == null || room.isEmpty) throw StateError('回放缓存不存在');
          BjyServer.playLocalPlayback(room);
        } else {
          final path = record?.localPath;
          if (path == null || !await File(path).exists()) {
            _cache.markFailed(id);
            if (mounted) MDTotast.error('缓存文件不存在，请重新下载');
            return;
          }
          if (!mounted) return;
          await AppRouter.pushNamed<void>(
            context,
            RouterNames.video,
            queryParameters: {
              'url': path,
              'title': data.name,
              'courseTitle': args.title,
              'cover': args.cover,
              'courseId': args.courseId,
              'courseType': args.courseType,
              'sectionId': data.id,
              'sectionType': data.type,
              'sectionCourseId':
                  data.sectionCourseId ?? data.courseId ?? args.courseId,
            },
          );
        }
      } catch (error) {
        Utils.log('CourseCachePage open local video failed: $error');
        _cache.markFailed(id);
        if (mounted) MDTotast.error('本地视频打开失败，请重新下载');
      }
      return;
    }
    if (_cache.state(id) == CacheState.downloading ||
        _cache.state(id) == CacheState.waiting) {
      return;
    }
    if (_cache.state(id) == CacheState.paused) {
      try {
        await _cache.resume(id, context: context);
      } catch (_) {
        if (mounted) MDTotast.error('恢复下载失败，请稍后重试');
      }
      return;
    }
    final live = data.cacheType == CacheType.playback;
    setState(() => _resolving.add(id));
    try {
      String? url;
      if (!live) {
        final result = await MDPost.sendApiSession(
          cmd: .cmdOssUrl,
          params: {
            'url': data.url,
            'jie_id': data.id,
            'course_id': data.sectionCourseId ?? data.courseId,
            'type': data.type,
          },
        );
        if (!result.isSuccess) throw StateError(result.msg ?? '视频加载失败');
        url = (result.data?['url'] ?? result.data?['m3u8_url'])?.toString();
        if (url == null || url.isEmpty) throw StateError('视频地址为空');
      }
      if (_cache.userId != owner) return;
      await _cache.download(
        data.copyWith(url: url),
        playbackParams: live
            ? {
                'type': data.type,
                'section_id': data.id,
                'get_hf_data_check': data.historyCheck ?? '',
              }
            : null,
      );
      if (mounted && _cache.state(id) == CacheState.failed) {
        MDTotast.error('下载失败，请点击重试');
      }
    } catch (error) {
      Utils.log('CourseCachePage download failed: $error');
      if (_cache.userId == owner) _cache.markFailed(id);
      if (mounted && _cache.userId == owner) MDTotast.error('下载失败，请点击重试');
    } finally {
      if (mounted) setState(() => _resolving.remove(id));
    }
  }

  String? _chapterKey(CacheData data) {
    final chapter = data.chaptId?.trim();
    if (chapter == null || chapter.isEmpty) return null;
    return '${data.courseType}_${data.courseId}_$chapter';
  }

  // 全量数据按需构建，章节标题只在该章第一节之前展示。
  Widget _listItem(CacheData data, int index, List<CacheData> items) {
    final chapter = _chapterKey(data);
    if (chapter == null) return _row(data);
    final expanded = !_collapsed.contains(chapter);
    final showHeader = index == 0 || _chapterKey(items[index - 1]) != chapter;
    return Column(
      children: [
        if (showHeader)
          ListTile(
            title: Text(
              data.chaptName ?? '',
              style: TextStyle(
                color: AppColors.title,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: AppColors.content,
            ),
            splashColor: AppColors.transparent,
            onTap: () => setState(() {
              expanded ? _collapsed.add(chapter) : _collapsed.remove(chapter);
            }),
          ),
        if (expanded) _row(data, depth: 1),
      ],
    );
  }

  Widget _row(CacheData data, {int depth = 0}) {
    final id = data.prid;
    final state = _cache.state(id);
    final busy = state == CacheState.downloading;
    final preparing =
        _resolving.contains(id) &&
        (state == CacheState.ready || state == CacheState.failed);
    final label = preparing ? '准备下载' : state.label;
    return ListTile(
      contentPadding: EdgeInsets.only(left: 16 + depth * 12, right: 16),
      splashColor: AppColors.transparent,
      title: Text(
        data.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppColors.title, fontSize: 14),
      ),
      trailing: Tooltip(
        message: label,
        child: Semantics(
          label: label,
          button: true,
          child: Material(
            color: state == CacheState.failed
                ? AppColors.paleOrange
                : AppColors.lightTheme,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () => _open(data),
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStatePropertyAll(AppColors.transparent),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.asset(state.icon, width: 22, height: 22),
                    if (busy)
                      Text(
                        '${((_cache.progress[id] ?? 0) * 100).clamp(0, 100).toInt()}%',
                        style: TextStyle(fontSize: 9, color: AppColors.theme),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      onTap: () => _open(data),
    );
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _cache,
    child: Consumer<CacheServer>(
      builder: (context, cache, child) {
        final items = _live ? args.zbcaches : args.lbcaches;
        return MDPageBackground(
          child: Scaffold(
            backgroundColor: AppColors.transparent,
            appBar: MDAppBar(
              title: '视频缓存',
              centerTitle: false,
              backgroundColor: AppColors.transparent,
            ),
            body: Column(
              children: [
                if (args.zbcaches.isNotEmpty || args.lbcaches.isNotEmpty)
                  Row(
                    children: [
                      if (args.zbcaches.isNotEmpty) _tab('直播回放', true),
                      if (args.lbcaches.isNotEmpty) _tab('录播视频', false),
                    ],
                  ),
                if (_ready)
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              '没有可下载的视频～',
                              style: TextStyle(
                                color: AppColors.content,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.builder(
                            key: ValueKey(_live),
                            padding: const EdgeInsets.only(top: 12, bottom: 16),
                            itemCount: items.length,
                            itemBuilder: (context, index) =>
                                _listItem(items[index], index, items),
                          ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _tab(String title, bool live) => Expanded(
    child: TextButton(
      style: TextButton.styleFrom(
        splashFactory: NoSplash.splashFactory,
        foregroundColor: _live == live ? AppColors.theme : AppColors.content,
      ),
      onPressed: () {
        if (_live != live) setState(() => _live = live);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: _live == live ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          Container(
            width: 24,
            height: 3,
            decoration: BoxDecoration(
              color: _live == live ? AppColors.theme : AppColors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    ),
  );
}
