import 'package:flutter/material.dart';

import '../../utils/utils.dart';

const courseCardCategories = [
  ('gk', '公开课'),
  ('bs', '笔试课'),
  ('ms', '面试课'),
  ('ydy', '一对一'),
  ('zx', '微课堂'),
];

class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.live = false,
  });

  final CourseCardData course;
  final VoidCallback onTap;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final metadata = [
      if (course.hours.isNotEmpty) '共 ${course.hours} 课时',
      if (course.teacher.isNotEmpty) course.teacher,
      if (course.subtitle.isNotEmpty) course.subtitle,
    ].join(' · ');
    final radius = BorderRadius.circular(14);
    final category = course.isLive
        ? '正在直播'
        : courseCardCategories
              .where((item) => item.$1 == course.type)
              .map((item) => item.$2)
              .firstOrNull;
    final content = Row(
      crossAxisAlignment: live
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      children: [
        Flexible(
          flex: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 96),
                      child: AspectRatio(
                        aspectRatio: 1.6,
                        child: MDNetImage(imageUrl: course.picture),
                      ),
                    ),
                  ),
                  if (category != null)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.courseTag,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(6),
                          bottomLeft: Radius.circular(8),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (live && course.time.isNotEmpty)
                Text(
                  course.time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.content, fontSize: 11),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                course.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.title,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (course.tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (index, tag) in course.tags.indexed)
                          Padding(
                            padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: index.isEven
                                    ? AppColors.paleOrange
                                    : AppColors.lightTheme,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    color: index.isEven
                                        ? AppColors.warningTitle
                                        : AppColors.theme,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (metadata.isNotEmpty)
                Text(
                  metadata,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.content, fontSize: 10),
                ),
              if (!live) const Spacer(),
              const SizedBox(height: 6),
              if (live)
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '进入课堂 ↗',
                    style: TextStyle(color: AppColors.theme),
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        children: [
                          Text(
                            course.money.mdToPrice(),
                            style: TextStyle(
                              color: AppColors.price,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (course.oldMoney.mdToOldPrice().isNotEmpty)
                            Text(
                              course.oldMoney.mdToOldPrice(),
                              style: TextStyle(
                                color: AppColors.content,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (course.look.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${course.look}人浏览',
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.content,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.paleBlue),
        borderRadius: radius,
      ),
      child: InkWell(
        borderRadius: radius,
        splashFactory: NoSplash.splashFactory,
        onTap: onTap,
        child: Padding(
          padding: live
              ? const EdgeInsets.all(10)
              : const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: live ? content : IntrinsicHeight(child: content),
        ),
      ),
    );
  }
}

class CourseCardData {
  const CourseCardData({
    this.id = '',
    this.type = '',
    this.picture = '',
    this.title = '',
    this.subtitle = '',
    this.look = '',
    this.money = '',
    this.oldMoney = '',
    this.teacher = '',
    this.hours = '',
    this.time = '',
    this.tags = const [],
    this.isLive = false,
  });

  CourseCardData.fromJson(Map<String, Object?> json, {bool live = false})
    : isLive = false,
      id = (live ? json.mdString('course_id') : null) ?? json.mdStringOr('id'),
      type =
          (live ? json.mdString('course_type') : null) ??
          json.mdStringOr('type'),
      picture =
          json.mdString('img') ??
          json.mdString('photo') ??
          json.mdStringOr('picture'),
      title = json.mdString('name') ?? json.mdStringOr('title'),
      subtitle = json.mdString('sub_title') ?? json.mdStringOr('subtitle'),
      look = json.mdString('view') ?? json.mdStringOr('look'),
      money = json.mdStringOr('money'),
      oldMoney = json.mdStringOr('old_money'),
      teacher = json.mdStringOr('teacher_name'),
      hours = json.mdStringOr('keshi'),
      time = [
        json.mdString('start_time_text') ?? json.mdStringOr('start'),
        json.mdString('end_time_text') ?? json.mdStringOr('end'),
      ].where((value) => value.isNotEmpty).join('–'),
      tags = switch (json['label_list'] ?? json['tag']) {
        List values =>
          values.whereType<String>().where((tag) => tag.isNotEmpty).toList(),
        _ => const [],
      };

  final String id;
  final String type;
  final String picture;
  final String title;
  final String subtitle;
  final String look;
  final String money;
  final String oldMoney;
  final String teacher;
  final String hours;
  final String time;
  final List<String> tags;
  final bool isLive;
}
