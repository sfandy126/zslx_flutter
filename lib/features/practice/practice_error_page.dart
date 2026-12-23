import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/utils.dart';
import 'practice_question_list.dart';
import 'practice_progress.dart';

class PracticeErrorPage extends StatelessWidget {
  const PracticeErrorPage({super.key, this.study = false});

  final bool study;

  @override
  Widget build(BuildContext context) {
    final isStudy = context.watch<PracticeProgress?>()?.study ?? study;
    return PracticeQuestionList(
      title: '错题本',
      command: MDCmd.cmdPracticeWrongList,
      source: 'wrong',
      study: isStudy,
      hint: isStudy ? '背题不会改变错题记录。' : '答对后自动移出，原报告保留。',
      action: isStudy ? '开始背题' : '错题重练',
      emptyText: '暂时没有错题',
      timeLabel: '答错于',
      trailing: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isStudy ? '背题' : '做题',
            style: TextStyle(
              color: AppColors.theme,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(
            Icons.chevron_right,
            size: 17,
            color: AppColors.practiceMuted,
          ),
        ],
      ),
    );
  }
}
