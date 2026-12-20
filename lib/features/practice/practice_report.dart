part of 'practice_session_page.dart';

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.card,
    required this.study,
    required this.onJump,
    this.position,
    this.onClose,
    this.onFinish,
  });
  final List<String> card;
  final bool study;
  final int? position;
  final ValueChanged<int> onJump;
  final VoidCallback? onClose, onFinish;

  Widget _item(int index) {
    final state = card[index];
    final (label, color, background) = switch (state) {
      'right' => ('正确', _green, AppColors.liveTagMint),
      'wrong' => ('错误', _red, AppColors.liveIconBackground),
      'recorded' => ('已答', AppColors.practiceBlue, AppColors.paleBlue),
      _ => ('未答', _muted, AppColors.blueWhite),
    };
    final current = index + 1 == position;
    return Semantics(
      label: '第 ${index + 1} 题 $label',
      selected: current,
      button: true,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: color,
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          side: BorderSide(
            color: current ? AppColors.theme : AppColors.liveCardBorder,
            width: current ? 2 : 1,
          ),
        ),
        onPressed: () => onJump(index + 1),
        child: Text('${index + 1}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int count(String value) => card.where((e) => e == value).length;
    final left = count('pending'), done = card.length - left;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '答题卡',
                style: TextStyle(
                  fontSize: 18,
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text('已答 $done / ${card.length}', style: _caption),
            if (onClose != null)
              IconButton(
                tooltip: '关闭',
                onPressed: onClose,
                icon: const Icon(Icons.close, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 6,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.liveCardBorder,
            borderRadius: BorderRadius.circular(4),
          ),
          child: FractionallySizedBox(
            widthFactor: done / card.length,
            alignment: Alignment.centerLeft,
            child: ColoredBox(color: AppColors.theme),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            if (study)
              Text('已答 $done', style: TextStyle(color: AppColors.theme))
            else ...[
              Text(
                "答对 ${count('right')}",
                style: const TextStyle(color: _green),
              ),
              Text("答错 ${count('wrong')}", style: const TextStyle(color: _red)),
            ],
            Text('未答 $left', style: const TextStyle(color: _muted)),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 5,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          mainAxisExtent: 42,
          children: List.generate(card.length, _item),
        ),
        if (onFinish != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onFinish,
            child: Text(study ? '结束背题' : '结束练习'),
          ),
        ],
      ],
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({
    required this.session,
    required this.card,
    required this.study,
    required this.controller,
    required this.onJump,
    required this.onRetry,
  });
  final _Data session;
  final List<String> card;
  final bool study;
  final ScrollController controller;
  final ValueChanged<int> onJump;
  final ValueChanged<bool> onRetry;

  Widget _stat(String label, int count, Color color) => Expanded(
    child: Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(label, style: _caption),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    int count(String value) => card.where((e) => e == value).length;
    final total = card.length,
        left = count('pending'),
        bad = count('wrong'),
        right = count('right');
    final done = total - left;
    final accuracy = session.mdInt('accuracy');
    final retry = session.mdIntOr('retry_count', total);
    final source = study
        ? '背题'
        : switch (session['source']) {
            'category' => '专项练习',
            'wrong' => '错题本',
            'favorite' => '我的收藏',
            'retry' => '整场重练',
            'retry_wrong' => '重练本场错题',
            'direct' => '指定题目',
            _ => '做题',
          };
    final date = practiceDate(session.mdStringOr('finished_at'));
    return SingleChildScrollView(
      controller: controller,
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Text(
            session.mdStringOr('title'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: _ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(date.isEmpty ? source : '$source · $date', style: _caption),
          const SizedBox(height: 18),
          SizedBox.square(
            dimension: 142,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  transform: const GradientRotation(-1.5707963267948966),
                  colors: [
                    study ? _green : AppColors.theme,
                    AppColors.liveCardBorder,
                  ],
                  stops: List.filled(
                    2,
                    study ? done / total : ((accuracy ?? 0) / 100).clamp(0, 1),
                  ),
                ),
              ),
              child: Container(
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      study
                          ? '$done / $total'
                          : accuracy == null
                          ? '—'
                          : '$accuracy%',
                      style: TextStyle(
                        fontSize: study ? 25 : 30,
                        fontWeight: FontWeight.bold,
                        color: study ? _green : AppColors.theme,
                      ),
                    ),
                    Text(study ? '已背题数' : '正确率', style: _caption),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (study)
            Text('已完成 $done 题，未答 $left 题。', style: const TextStyle(color: _ink))
          else
            Row(
              children: [
                _stat('已答', done, _ink),
                _stat('未答', left, _muted),
                _stat('答对', right, _green),
                _stat('答错', bad, _red),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            study ? '背题仅记录选择，不判分，不更新错题本。' : '共 $total 题，正确率按已答题计算。',
            style: _caption,
          ),
          if (retry < total)
            Text(
              '重${study ? '背' : '练'}时将跳过 ${total - retry} 道已下架题。',
              style: _caption,
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: retry > 0 ? () => onRetry(false) : null,
                  child: Text(study ? '再背一次' : '再练一次'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => onJump(1),
                  child: Text(study ? '回顾选择' : '逐题回顾'),
                ),
              ),
            ],
          ),
          if (!study && bad > 0)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: session.mdBoolOr('can_retry_wrong')
                    ? () => onRetry(true)
                    : null,
                child: const Text('重练本次错题'),
              ),
            ),
          const SizedBox(height: 18),
          _line,
          const SizedBox(height: 18),
          _AnswerCard(card: card, study: study, onJump: onJump),
        ],
      ),
    );
  }
}
