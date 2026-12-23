import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import 'practice_question_list.dart';
import 'practice_progress.dart';

class PracticeFavoritePage extends StatefulWidget {
  const PracticeFavoritePage({super.key, this.study = false});
  final bool study;

  @override
  State<PracticeFavoritePage> createState() => _PracticeFavoritePageState();
}

class _PracticeFavoritePageState extends State<PracticeFavoritePage> {
  final _requestIds = <String, String>{};
  bool _saving = false;

  Future<void> _remove(String id, VoidCallback refresh) async {
    if (_saving || id.isEmpty) return;
    _saving = true;
    MDTotast.showLoading();
    final MDResult result;
    try {
      result = await MDPost.sendApiSession(
        cmd: MDCmd.cmdPracticeSetFavorite,
        params: {
          'question_id': id,
          'favorite': false,
          'request_id': _requestIds.putIfAbsent(id, () => const Uuid().v4()),
        },
      );
    } finally {
      _saving = false;
      MDTotast.hideLoading();
    }
    if (!mounted) return;
    if (result.state == ResultState.outed) {
      await AppRouter.pushNamed(context, RouterNames.login);
      if (mounted) refresh();
      return;
    }
    if (!result.isSuccess) {
      MDTotast.error(result.msg ?? '取消收藏失败');
      return;
    }
    _requestIds.remove(id);
    refresh();
    MDTotast.success('已取消收藏');
  }

  @override
  Widget build(BuildContext context) {
    final isStudy = context.watch<PracticeProgress?>()?.study ?? widget.study;
    return PracticeQuestionList(
      title: '我的收藏',
      command: MDCmd.cmdPracticeFavorites,
      source: 'favorite',
      study: isStudy,
      hint: isStudy ? '背题只记进度，不判分。' : '按收藏时间倒序排列。',
      action: isStudy ? '开始背题' : '练习全部',
      emptyText: '还没有收藏的题目',
      timeLabel: '收藏于',
      trailing: (id, refresh) => IconButton(
        tooltip: '取消收藏',
        style: IconButton.styleFrom(overlayColor: AppColors.transparent),
        onPressed: () => _remove(id, refresh),
        icon: const Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.star_rounded, color: AppColors.practiceGold, size: 22),
            Icon(
              Icons.star_border_rounded,
              color: AppColors.goldenOrange,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
