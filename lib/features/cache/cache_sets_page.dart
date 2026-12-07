import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import 'cache_data.dart';
import 'cache_widgets.dart';

class CacheSetsPage extends StatelessWidget {
  const CacheSetsPage({required this.type, super.key});
  final CacheType type;
  @override
  Widget build(BuildContext context) => CacheScaffold(
    title: '${cacheTypeTitle(type)}缓存',
    builder: (context, server) {
      final pending = server.records(type, completed: false);
      final active = pending.where(
        (data) => server.state(data.prid) == CacheState.downloading,
      );
      final latest = active.isNotEmpty ? active.first : pending.firstOrNull;
      final courses = <String, List<CacheData>>{};
      for (final data in server.records(type, completed: true)) {
        courses.putIfAbsent(cacheCourseKey(data), () => []).add(data);
      }
      return ListView(
        children: [
          _heading('下载中'),
          if (latest == null)
            const CacheEmpty('暂无下载任务')
          else
            CacheCourseCard(
              data: latest,
              subtitle: latest.name,
              status:
                  '${server.state(latest.prid).label} · ${((server.progress[latest.prid] ?? 0) * 100).clamp(0, 100).toStringAsFixed(0)}%',
              onTap: () => AppRouter.pushNamed<void>(
                context,
                RouterNames.cacheState,
                queryParameters: {'type': type.name},
              ),
            ),
          _heading('已下载'),
          if (courses.isEmpty) const CacheEmpty('暂无已下载的视频'),
          ...courses.entries.map((entry) {
            final data = entry.value.first;
            return CacheDeleteRow(
              id: entry.key,
              onDelete: () => server.deleteCourse(data),
              child: CacheCourseCard(
                data: data,
                subtitle: '共${entry.value.length}个视频',
                onTap: () => AppRouter.pushNamed<void>(
                  context,
                  RouterNames.cacheEnd,
                  queryParameters: {
                    'type': type.name,
                    'courseId': data.courseId ?? '',
                    'courseType': data.courseType ?? '',
                  },
                ),
              ),
            );
          }),
        ],
      );
    },
  );
  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      title,
      style: TextStyle(
        color: AppColors.bigTitle,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
