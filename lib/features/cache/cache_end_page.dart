import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import 'cache_data.dart';
import 'cache_widgets.dart';

class CacheEndPage extends StatefulWidget {
  const CacheEndPage({
    required this.type,
    required this.courseId,
    required this.courseType,
    super.key,
  });
  final CacheType type;
  final String courseId, courseType;
  @override
  State<CacheEndPage> createState() => _CacheEndPageState();
}

class _CacheEndPageState extends State<CacheEndPage> {
  final Set<String> _collapsed = {};
  @override
  Widget build(BuildContext context) => CacheScaffold(
    title: '已下载${cacheTypeTitle(widget.type)}',
    builder: (context, server) {
      final items = server
          .completedCourse(widget.type, widget.courseId, widget.courseType)
          .reversed
          .toList();
      if (items.isEmpty) return const CacheEmpty('暂无已下载的视频');
      final groups = <String, List<CacheData>>{};
      for (final data in items) {
        final key = data.chaptId?.isNotEmpty == true
            ? 'chapter:${data.chaptId}'
            : 'section:${data.prid}';
        groups.putIfAbsent(key, () => []).add(data);
      }
      return ListView(
        children: [
          CacheCourseCard(
            data: items.first,
            subtitle: '共${items.length}个视频',
            fullTitle: true,
          ),
          ...groups.entries.map((entry) {
            final chapter = entry.key.startsWith('chapter:');
            final expanded = !_collapsed.contains(entry.key);
            return Column(
              children: [
                if (chapter)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.lightTheme,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.menu_book_outlined,
                        size: 19,
                        color: AppColors.theme,
                      ),
                    ),
                    minLeadingWidth: 32,
                    horizontalTitleGap: 10,
                    title: Text(
                      entry.value.first.chaptName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: SizedBox(
                      width: 24,
                      height: 24,
                      child: Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        size: 24,
                      ),
                    ),
                    splashColor: AppColors.transparent,
                    onTap: () => setState(() {
                      expanded
                          ? _collapsed.add(entry.key)
                          : _collapsed.remove(entry.key);
                    }),
                  ),
                if (!chapter || expanded)
                  ...entry.value.map(
                    (data) => CacheDeleteRow(
                      id: data.prid,
                      onDelete: () => server.delete(data.prid),
                      child: ListTile(
                        leading: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.theme,
                            shape: BoxShape.circle,
                          ),
                        ),
                        minLeadingWidth: 4,
                        horizontalTitleGap: 12,
                        contentPadding: EdgeInsets.only(
                          left: chapter ? 28 : 16,
                          right: 16,
                        ),
                        title: Text(
                          data.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: SizedBox(
                          width: 24,
                          height: 24,
                          child: Icon(
                            Icons.play_circle_outline,
                            size: 24,
                            color: AppColors.theme,
                          ),
                        ),
                        splashColor: AppColors.transparent,
                        onTap: () => playCached(context, data),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      );
    },
  );
}
