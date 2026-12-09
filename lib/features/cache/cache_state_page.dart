import 'dart:async';

import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import 'cache_data.dart';
import 'cache_widgets.dart';

class CacheStatePage extends StatelessWidget {
  const CacheStatePage({required this.type, super.key});
  final CacheType type;
  @override
  Widget build(BuildContext context) => CacheScaffold(
    title: '${cacheTypeTitle(type)}下载中',
    builder: (context, server) {
      final items = server.records(type, completed: false);
      if (items.isEmpty) return const CacheEmpty('暂无下载任务');
      return ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final data = items[index];
          final id = data.prid;
          final state = server.state(id);
          final downloading = state == CacheState.downloading;
          final downloaded = server.downloadedBytes[id] ?? 0;
          final total = server.totalBytes[id] ?? 0;
          final percent = ((server.progress[id] ?? 0) * 100)
              .clamp(0, 100)
              .toStringAsFixed(0);
          return CacheDeleteRow(
            id: id,
            onDelete: () => server.delete(id),
            child: ListTile(
              title: Text(
                data.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${state.label} · $percent%\n已下载：${downloaded == 0 ? '0 B' : cacheSize(downloaded)} / 总大小：${cacheSize(total)}',
                style: TextStyle(color: AppColors.content, fontSize: 12),
              ),
              isThreeLine: true,
              trailing: IconButton(
                tooltip: downloading
                    ? '暂停下载'
                    : state == CacheState.waiting
                    ? '立即下载'
                    : '恢复下载',
                style: IconButton.styleFrom(
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: AppColors.transparent,
                ),
                icon: Icon(
                  downloading
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  color: AppColors.theme,
                ),
                onPressed: () {
                  // 下载 Future 在整节完成后才结束，交互不阻塞列表。
                  unawaited(
                    cacheAction(
                      () => downloading
                          ? server.pause(id)
                          : server.resume(id, context: context),
                    ),
                  );
                },
              ),
            ),
          );
        },
      );
    },
  );
}
