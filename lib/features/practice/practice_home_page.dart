import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/refresh_list_view.dart';
import 'practice_progress.dart';

class PracticeHomePage extends StatelessWidget {
  const PracticeHomePage({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: MDUser.defualt,
    child: Selector<MDUser, String?>(
      selector: (_, u) => u.uid,
      builder: (_, uid, _) => _Home(key: ValueKey(uid)),
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({super.key});
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late bool study = context.read<PracticeProgress?>()?.study ?? false;
  int generation = 0, loaded = 0;
  Map<String, dynamic> data = {};
  final expanded = <String>{};
  String get mode => study ? 'study' : 'practice';
  String get verb => study ? '背' : '做';
  int get total => data.mdIntOr('total');
  static const muted = AppColors.practiceMuted;
  static const ink = AppColors.practiceInk;
  static const blue = AppColors.practiceBlue;
  static const line = Divider(height: 1, color: AppColors.liveCardBorder);

  void reset(bool value) => setState(() {
    study = value;
    context.read<PracticeProgress?>()?.study = value;
    generation++;
    loaded = 0;
    data = {};
    expanded.clear();
  });

  Future<RefreshResult<Map<String, dynamic>>> load(int page) async {
    final id = generation;
    final res = await MDPost.sendApiSession(
      cmd: .cmdPracticeHome,
      params: {'page': page, 'mode': mode},
    );
    if (!mounted || id != generation) return RefreshResult.failed(null);
    if (res.state == ResultState.outed) {
      return RefreshResult.notLoggedIn(res.msg);
    }
    if (!res.isSuccess) return RefreshResult.failed(res.msg);
    final body = res.data;
    if (body == null || body['categories'] is! List) {
      return RefreshResult.failed('分类数据异常');
    }
    final items = (body['categories'] as List).cast<Map<String, dynamic>>();
    if (body.mdIntOr('page', page) != page) {
      return RefreshResult.success([], noMore: true);
    }
    setState(() {
      if (page == 1) {
        data = body;
        loaded = 0;
      }
      loaded += items.length;
    });
    return RefreshResult.success(
      items,
      noMore: items.isEmpty || loaded >= total,
    );
  }

  Future<void> open(
    Map<String, dynamic> args, {
    RouterNames route = RouterNames.practiceSession,
  }) async {
    if (!MDUser.defualt.islogined) {
      await AppRouter.pushNamed(context, RouterNames.login);
      return;
    }
    await AppRouter.pushNamed(
      context,
      route,
      queryParameters: route == RouterNames.practiceSession
          ? const {}
          : {'mode': mode},
      extra: route == RouterNames.practiceSession
          ? {'mode': mode, ...args}
          : null,
    );
    if (mounted) reset(context.read<PracticeProgress?>()?.study ?? study);
  }

  void start(Map<String, dynamic> c) =>
      open({'source': 'category', 'category_id': c['category_id']});

  Widget label(
    String text,
    double size, {
    Color color = ink,
    bool bold = true,
  }) => Text(
    text,
    overflow: TextOverflow.ellipsis,
    maxLines: 1,
    style: TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
    ),
  );
  Widget tap(VoidCallback action, Widget child) => InkWell(
    onTap: action,
    splashFactory: NoSplash.splashFactory,
    highlightColor: AppColors.transparent,
    child: child,
  );
  BoxDecoration box({
    Color color = Colors.white,
    double radius = 16,
    bool top = false,
    bool bottom = false,
  }) => BoxDecoration(
    color: color,
    borderRadius: top || bottom
        ? BorderRadius.vertical(
            top: Radius.circular(top ? radius : 0),
            bottom: Radius.circular(bottom ? radius : 0),
          )
        : BorderRadius.circular(radius),
  );
  Widget toggle(bool value) {
    final selected = study == value;
    final color = selected
        ? (value ? AppColors.practiceStudy : blue)
        : AppColors.startCaption;
    return Expanded(
      child: tap(
        () => value == study ? null : reset(value),
        Container(
          height: 40,
          decoration: selected ? box(radius: 12) : null,
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(
                  value ? Icons.menu_book_outlined : Icons.edit_outlined,
                  size: 17,
                  color: color,
                ),
                const SizedBox(width: 6),
                label(value ? '背题' : '做题', 16, color: color),
                const SizedBox(width: 6),
                label(value ? '不看答案' : '逐题判分', 12, color: color, bold: false),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String action(Map<String, dynamic> c, {bool sub = false}) {
    final done = c.mdIntOr('completed');
    if (c['open_state'] == 'finish') return '结束练习';
    if (c['open_state'] == 'resume') return '${sub ? '接着' : '继续'}$verb题';
    if (done > 0 && done >= c.mdIntOr('total')) return '再$verb一次';
    return '${done > 0 ? (sub ? '接着' : '继续') : '开始'}$verb题';
  }

  Widget progress(int done, int count, {bool hero = false}) => Container(
    height: 5,
    width: hero ? 70 : 54,
    clipBehavior: Clip.antiAlias,
    decoration: box(color: hero ? Colors.white30 : AppColors.liveCardBorder),
    child: FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: count > 0 ? (done / count).clamp(0, 1) : 0,
      child: DecoratedBox(
        decoration: box(color: hero ? AppColors.practiceGold : AppColors.theme),
      ),
    ),
  );
  Widget banner(Map<String, dynamic> c) {
    final resume = c['session_id'] != null;
    final done = c.mdIntOr(resume ? 'confirmed' : 'completed'),
        count = c.mdIntOr('total');
    return tap(
      () => resume ? open({'session_id': c['session_id']}) : start(c),
      AspectRatio(
        aspectRatio: 350 / 150,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              SvgPicture.asset(
                'assets/images/practice/practiceBanner.svg',
                fit: BoxFit.fill,
              ),
              Align(
                alignment: const Alignment(-.78, 0),
                child: FractionallySizedBox(
                  widthFactor: .50,
                  heightFactor: .82,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 174,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                study ? Icons.menu_book : Icons.access_time,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              label(
                                '${resume ? '上次' : '专项'}$verb题',
                                12,
                                color: Colors.white,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          label(
                            c.mdStringOr(resume ? 'title' : 'name'),
                            20,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              progress(done, count, hero: true),
                              const SizedBox(width: 8),
                              Flexible(
                                child: label(
                                  '已${study ? '背' : '答'} $done/$count 题',
                                  12,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 112,
                            height: 35,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.practiceCream,
                                  AppColors.practiceGold,
                                ],
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                label(
                                  resume
                                      ? (count > 0 && done == count
                                            ? '结束练习'
                                            : '继续$verb题')
                                      : action(c),
                                  14,
                                  color: AppColors.practiceBrown,
                                ),
                                const Icon(
                                  Icons.arrow_forward,
                                  size: 17,
                                  color: AppColors.practiceBrown,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget shortcut(String key, String name) => Expanded(
    child: tap(
      () => open(
        const {},
        route: key == 'wrong'
            ? RouterNames.practiceError
            : RouterNames.practiceFavorite,
      ),
      Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: box(),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 33,
              child: FittedBox(
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: box(
                    radius: 11,
                    color: key == 'wrong'
                        ? AppColors.liveIconBackground
                        : AppColors.practiceRose,
                  ),
                  child: Icon(
                    key == 'wrong'
                        ? Icons.book_outlined
                        : Icons.bookmark_outline,
                    color: key == 'wrong'
                        ? AppColors.coralOrange
                        : AppColors.practicePink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: label(name, 14),
              ),
            ),
            const SizedBox(width: 3),
            label(
              '${data.mdIntOr('${key}_count')}题',
              12,
              color: muted,
              bold: false,
            ),
          ],
        ),
      ),
    ),
  );
  Widget get header {
    final current =
        data.mdAs<Map<String, dynamic>>('resume') ??
        data
            .mdAs<List>('categories')
            ?.whereType<Map<String, dynamic>>()
            .firstOrNull;
    return Column(
      children: [
        SizedBox(
          height: 66,
          child: Row(
            children: [
              label('刷题', 25),
              const Spacer(),
              tap(
                () => open(const {}, route: RouterNames.practiceHistory),
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        'assets/images/course/history.svg',
                        width: 17,
                        colorFilter: const ColorFilter.mode(
                          blue,
                          BlendMode.srcIn,
                        ),
                      ),
                      const SizedBox(width: 6),
                      label('练习记录', 13, color: blue),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: box(color: AppColors.paleBlue),
          child: Row(children: [toggle(false), toggle(true)]),
        ),
        if (current != null) ...[const SizedBox(height: 14), banner(current)],
        const SizedBox(height: 14),
        Row(
          children: [
            shortcut('wrong', '错题本'),
            const SizedBox(width: 12),
            shortcut('favorite', '我的收藏'),
          ],
        ),
        const SizedBox(height: 14),
        if (total > 0)
          Container(
            decoration: box(top: true),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            height: 49,
            child: Row(
              children: [
                label('专项$verb题', 17),
                const SizedBox(width: 10),
                label('共 $total 类', 13, color: muted, bold: false),
              ],
            ),
          ),
      ],
    );
  }

  Widget icon(Map<String, dynamic> c, {bool small = false}) {
    final size = small ? 22.0 : 40.0;
    final url = c.mdStringOr('icon_url').trim();
    if (url.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: box(color: AppColors.border, radius: size * .28),
      );
    }
    return MDNetImage(
      imageUrl: url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      fallback: const SizedBox.shrink(),
    );
  }

  Widget subRow(Map<String, dynamic> c) => tap(
    () => start(c),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          icon(c, small: true),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(c.mdStringOr('name'), 13),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: label(
                        '${c.mdIntOr('completed')} / ${c.mdIntOr('total')} 题',
                        12,
                        color: muted,
                        bold: false,
                      ),
                    ),
                    label(action(c, sub: true), 13, color: blue),
                    const Icon(Icons.chevron_right, size: 16, color: blue),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  Widget row(BuildContext context, Map<String, dynamic> c, int index) {
    final id = c.mdStringOr('category_id');
    final children =
        c.mdAs<List>('children')?.whereType<Map<String, dynamic>>().toList() ??
        [];
    final active = expanded.contains(id);
    final done = c.mdIntOr('completed'), count = c.mdIntOr('total');
    final primary = action(c).startsWith('继续');
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          line,
          SizedBox(
            height: 71,
            child: Row(
              children: [
                Expanded(
                  child: tap(
                    () {
                      if (children.isEmpty) return start(c);
                      setState(() {
                        if (!expanded.remove(id)) expanded.add(id);
                      });
                    },
                    Row(
                      children: [
                        icon(c),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: label(
                                      c.mdStringOr('name'),
                                      15,
                                      color: active ? blue : ink,
                                    ),
                                  ),
                                  if (children.isNotEmpty)
                                    Icon(
                                      active
                                          ? Icons.keyboard_arrow_up
                                          : Icons.keyboard_arrow_down,
                                      size: 21,
                                      color: active ? blue : muted,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  children: [
                                    progress(done, count),
                                    const SizedBox(width: 8),
                                    label(
                                      '已$verb $done/$count 题',
                                      12,
                                      color: muted,
                                      bold: false,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                tap(
                  () => start(c),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 1.5,
                    ),
                    child: Container(
                      width: 70,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: box(
                        color: primary ? blue : AppColors.blueWhite,
                        radius: 15,
                      ),
                      child: label(
                        action(c),
                        12,
                        color: primary ? Colors.white : blue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (active && children.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: box(color: AppColors.blueWhite, radius: 12),
              child: Column(
                children: [
                  for (final sub in children) ...[
                    if (sub != children.first) line,
                    subRow(sub),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.blueWhite,
    child: SafeArea(
      bottom: false,
      child: RefreshListView<Map<String, dynamic>>(
        key: ValueKey(generation),
        onData: load,
        onLogin: () => AppRouter.pushNamed(context, RouterNames.login),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        header: header,
        itemBuilder: row,
        noMoreView: Container(
          decoration: box(bottom: true),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              line,
              Padding(
                padding: const EdgeInsets.all(16),
                child: label('已显示全部 $total 类', 12, color: muted, bold: false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
