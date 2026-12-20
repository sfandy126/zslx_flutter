import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import 'practice_paged_list.dart';

typedef _Question = Map<String, dynamic>;

class PracticeQuestionList extends StatelessWidget {
  const PracticeQuestionList({
    super.key,
    required this.title,
    required this.command,
    required this.source,
    required this.study,
    required this.hint,
    required this.action,
    required this.emptyText,
    required this.timeLabel,
    required this.trailing,
  });

  final String title, source, hint, action, emptyText, timeLabel;
  final MDCmd command;
  final bool study;
  final Widget Function(String id, VoidCallback refresh) trailing;

  static const _maxRun = 20;
  static const _caption = TextStyle(
    color: AppColors.practiceMuted,
    fontSize: 12,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );
  Future<void> _start(
    BuildContext context,
    VoidCallback refresh, [
    String? id,
  ]) async {
    if (id != null && id.isEmpty) {
      MDTotast.error('题目编号缺失');
      return;
    }
    final home = await AppRouter.pushNamed<bool>(
      context,
      RouterNames.practiceSession,
      extra: {
        'mode': study ? 'study' : 'practice',
        'source': source,
        'question_id': ?id,
      },
    );
    if (!context.mounted) return;
    if (home == true) {
      AppRouter.pop(context);
      return;
    }
    refresh();
  }

  Widget _header(BuildContext context, int total, VoidCallback refresh) {
    final buttonLabel = total > _maxRun
        ? (study ? '背前 20 题' : '练前 20 题')
        : action;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 19),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '共 $total 道题',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.practiceInk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(hint, style: _caption),
              ],
            ),
          ),
          if (total > 0) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => _start(context, refresh),
              style: FilledButton.styleFrom(
                minimumSize: const Size(74, 43),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                backgroundColor: AppColors.theme,
                foregroundColor: AppColors.white,
                overlayColor: AppColors.transparent,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(buttonLabel),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, _Question q, VoidCallback refresh) {
    final id = q.mdStringOr('question_id');
    final kind = switch (q['kind']) {
      'multi' => '多选题',
      'judge' => '判断题',
      'single' => '单选题',
      _ => '',
    };
    final category = [
      q.mdStringOr('category_path'),
      kind,
    ].where((s) => s.isNotEmpty).join(' · ');
    final summary = q.mdStringOr('summary').trim();
    final thumb = q.mdStringOr('thumb_url').trim();
    final date = practiceDate(q.mdStringOr('event_at'));
    return InkWell(
      onTap: () => _start(context, refresh, id),
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category, style: _caption),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (thumb.isNotEmpty) ...[
                        MDNetImage(
                          imageUrl: thumb,
                          width: 46,
                          height: 46,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          summary.isEmpty ? '请观察图片后作答' : summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.6,
                            color: AppColors.practiceInk,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (date.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('$timeLabel $date', style: _caption),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            trailing(id, refresh),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PracticePagedList(
    title: title,
    command: command,
    emptyText: emptyText,
    header: (total, refresh) => _header(context, total, refresh),
    row: (item, refresh) => _row(context, item, refresh),
  );
}
