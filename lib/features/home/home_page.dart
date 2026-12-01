import 'dart:async';
import 'dart:math' as math;

import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../services/bjy_server.dart';
import '../../utils/utils.dart';
import '../../widgets/page_background.dart';
import '../../widgets/refresh_list_view.dart';
import '../article/article_card.dart';
import '../courses/course_card.dart';
import 'home_alert.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onOpenNews});

  final VoidCallback? onOpenNews;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _hasLoadedHome = false;
  String _hotCategory = '';
  int _liveIndex = 0;
  bool _openingLive = false;
  final _homeListKey = GlobalKey<RefreshListViewState<_HomeData>>();
  late final HomeAlertManager _alertManager;

  @override
  void initState() {
    super.initState();
    _alertManager = HomeAlertManager(
      contextProvider: () => mounted ? context : null,
    )..start();
    unawaited(MDUser.defualt.updateData());
    unawaited(_fakeDeleteOrders());
  }

  /// 进入首页时，已登录用户清理无效订单
  Future<void> _fakeDeleteOrders() async {
    if (MDUser.defualt.uid == null) return;
    try {
      await MDPost.sendApiSession(cmd: .courseOrderFakeDel);
    } catch (error) {
      Utils.log('fake delete orders failed: $error');
    }
  }

  @override
  void dispose() {
    _alertManager.dispose();
    super.dispose();
  }

  Future<RefreshResult<_HomeData>> _loadHome() async {
    final shouldRefreshAlerts = _hasLoadedHome;
    _hasLoadedHome = true;
    final resultFuture = MDPost.sendApiSession(
      cmd: .home,
      params: {'include_news': 1, 'include_live': 1},
    );
    if (shouldRefreshAlerts) {
      await Future.wait<void>([
        resultFuture.then<void>((_) {}),
        _alertManager.loadData(),
      ]);
    }

    final result = await resultFuture;
    if (result.isSuccess) {
      _liveIndex = 0;
      return RefreshResult.success([_HomeData.fromJson(result.data)]);
    }
    return RefreshResult.failed(result.msg ?? '首页数据加载失败');
  }

  Future<void> _openCourseDetail(String id, String type) async {
    if (id.isEmpty || type.isEmpty) return;
    await AppRouter.pushNamed<void>(
      context,
      RouterNames.courseDetail,
      queryParameters: {'id': id, 'type': type},
    );
  }

  Future<void> _openLive(_HomeLiveCourse course) async {
    if (_openingLive) return;
    if (!course.isPurchased && course.type != 'gk') {
      await _openCourseDetail(course.id, course.type);
      if (mounted) _homeListKey.currentState?.refresh();
      return;
    }
    if (course.sectionId.isEmpty || course.sectionType.isEmpty) {
      MDTotast.error('暂无课堂信息');
      return;
    }

    _openingLive = true;
    try {
      if (!MDUser.defualt.islogined) {
        await AppRouter.pushNamed<void>(context, RouterNames.login);
      }
      if (!mounted || !MDUser.defualt.islogined) return;
      await BjyServer.loadAndToLive(
        params: {'type': course.sectionType, 'section_id': course.sectionId},
      );
    } catch (error) {
      Utils.log('HomePage open live failed: $error');
      if (mounted) MDTotast.error('直播打开失败，请稍后重试');
    } finally {
      _openingLive = false;
    }
  }

  void _openWeb(String url) {
    if (url.isEmpty) return;
    AppRouter.pushNamed<void>(
      context,
      RouterNames.web,
      queryParameters: {'url': url},
    );
  }

  void _openCourseList([String type = '']) {
    AppRouter.pushNamed<void>(
      context,
      RouterNames.courseList,
      queryParameters: {'type': type},
    );
  }

  void _openArticle(ArticleSummary article, String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      MDTotast.error('资讯地址无效');
      return;
    }
    AppRouter.pushNamed<void>(
      context,
      RouterNames.articleDetail,
      queryParameters: {
        'url': url,
        'special': article.special,
        'id': article.id,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MDPageBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: RefreshListView<_HomeData>(
                  key: _homeListKey,
                  padding: const EdgeInsets.only(bottom: 16),
                  enableLoadMore: false,
                  onData: (_) => _loadHome(),
                  itemBuilder: (context, data, index) =>
                      _buildHomeContent(data),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/images/home/homeLogo.svg',
                height: 42,
                semanticsLabel: '卓仕遴选',
              ),
              const Spacer(),
              IconButton(
                tooltip: '收藏',
                onPressed: () =>
                    AppRouter.pushNamed<void>(context, RouterNames.favorites),
                icon: Assets.images.public.zsfavorited.svg(
                  width: 24,
                  height: 24,
                ),
                style: IconButton.styleFrom(
                  splashFactory: NoSplash.splashFactory,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Material(
            color: AppColors.white,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: AppColors.paleBlue),
              borderRadius: BorderRadius.circular(14),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              splashFactory: NoSplash.splashFactory,
              onTap: () =>
                  AppRouter.pushNamed<void>(context, RouterNames.search),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: AppColors.title, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '搜索公告、课程相关资讯',
                        style: TextStyle(
                          color: AppColors.content,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    Text(
                      '去搜索',
                      style: TextStyle(color: AppColors.content, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeContent(_HomeData data) {
    const hotIconFallback = Icon(
      Icons.local_fire_department_outlined,
      color: AppColors.goldenOrange,
      size: 18,
    );
    final hotCourses = data.hotCourses
        .where((course) => _hotCategory.isEmpty || course.type == _hotCategory)
        .toList();
    return Column(
      children: [
        _HomeBannerCarousel(
          banners: data.banners,
          onTap: (banner) {
            const courseTypes = {'gk', 'bs', 'ms', 'ydy', 'zx'};
            if (courseTypes.contains(banner.jumpType)) {
              _openCourseDetail(banner.jumpId, banner.jumpType);
            } else if (banner.url.isNotEmpty) {
              _openWeb(banner.url);
            } else if (banner.jumpType == 'article') {
              AppRouter.pushNamed<void>(
                context,
                RouterNames.articleDetail,
                queryParameters: {
                  'url': banner.url,
                  'special': banner.special,
                  'id': banner.jumpId,
                },
              );
            }
          },
        ),
        const SizedBox(height: 16),
        _CategorySection(onTap: _openCourseList),
        if (data.liveCourses.isNotEmpty) _buildLive(data.liveCourses),
        _SectionHeader(
          title: '热门课程',
          icon: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.paleOrange,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SizedBox(
              width: 28,
              height: 28,
              child: Center(
                child: SvgPicture.asset(
                  'assets/images/home/zs_hot.svg',
                  width: 18,
                  height: 18,
                  placeholderBuilder: (_) => hotIconFallback,
                  errorBuilder: (_, _, _) => hotIconFallback,
                ),
              ),
            ),
          ),
          onAction: () => _openCourseList(_hotCategory),
        ),
        Theme(
          data: Theme.of(context)
              .copyWith(splashFactory: NoSplash.splashFactory),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                for (final (type, title) in [
                  ('', '全部'),
                  ...courseCardCategories,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(title),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                      visualDensity: const VisualDensity(vertical: -2),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                      chipAnimationStyle: ChipAnimationStyle(
                        selectAnimation: AnimationStyle.noAnimation,
                      ),
                      selected: _hotCategory == type,
                      selectedColor: AppColors.lightTheme,
                      backgroundColor: AppColors.white,
                      showCheckmark: false,
                      side: const BorderSide(color: AppColors.paleBlue),
                      onSelected: (_) => setState(() => _hotCategory = type),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (hotCourses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Text(
              '暂无热门课程',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.content, fontSize: 14),
            ),
          )
        else
          ...hotCourses.map(
            (course) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: CourseCard(
                course: course,
                onTap: () => _openCourseDetail(course.id, course.type),
              ),
            ),
          ),
        if (data.news.isNotEmpty) ...[
          _SectionHeader(
            title: '近期公告',
            icon: Icon(Icons.auto_awesome, color: AppColors.theme, size: 20),
            onAction: widget.onOpenNews,
          ),
          for (final (article, url) in data.news)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () => _openArticle(article, url),
                  child: ArticleCard(article: article),
                ),
              ),
            ),
        ],
        const SizedBox(height: 26),
        Text(
          '卓仕遴选  ·  专注遴选，陪伴成长',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.content,
            fontSize: 10,
            letterSpacing: 2,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildLive(List<_HomeLiveCourse> courses) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [AppColors.livePanelStart, AppColors.livePanelEnd],
        ),
        border: Border.all(color: AppColors.paleBlue),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -57,
            right: -40,
            child: IgnorePointer(
              child: Container(
                width: 168,
                height: 168,
                decoration: const BoxDecoration(
                  color: AppColors.livePanelArc,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(15),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.livePanelArcCenter,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.paleBlue),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: _buildLiveContent(courses),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveCard(_HomeLiveCourse course) {
    const coverAspectRatio = 1.44;
    const columnGap = 16.0;
    final radius = BorderRadius.circular(14);
    void openLive() => _openLive(course);
    final metadata = [
      if (course.hours.isNotEmpty) '共${course.hours}课时',
      if (course.teacher.isNotEmpty) course.teacher,
    ].join(' · ');
    final tagColors = [
      (AppColors.seaGreen, AppColors.liveTagMint),
      (AppColors.liveTagPurple, AppColors.liveTagLavender),
      (AppColors.coralOrange, AppColors.liveIconBackground),
    ];
    return Material(
      color: AppColors.white,
      surfaceTintColor: AppColors.transparent,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.liveCardBorder),
        borderRadius: radius,
      ),
      child: InkWell(
        borderRadius: radius,
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStatePropertyAll(AppColors.transparent),
        onTap: () => _openCourseDetail(course.id, course.type),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 11, 11, 0),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final coverWidth =
                        (constraints.maxWidth - columnGap) * 2 / 5;
                    final coverHeight = (coverWidth / coverAspectRatio).clamp(
                      0.0,
                      constraints.maxHeight,
                    );
                    return Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: coverHeight,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: AspectRatio(
                                aspectRatio: coverAspectRatio,
                                child: InkWell(
                                  onTap: openLive,
                                  splashFactory: NoSplash.splashFactory,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Semantics(
                                    label: '打开直播',
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: Container(
                                            clipBehavior: Clip.antiAlias,
                                            decoration: BoxDecoration(
                                              color:
                                                  AppColors.liveCoverBackground,
                                              border: Border.all(
                                                color:
                                                    AppColors.liveCoverBorder,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: MDNetImage(
                                              imageUrl: course.picture,
                                              fit: BoxFit.contain,
                                              preserveImageAspectRatio: true,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          right: 6,
                                          bottom: 6,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: AppColors.theme,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: AppColors.lightSkyBlue,
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(3),
                                              child: Icon(
                                                Icons.play_arrow_rounded,
                                                size: 16,
                                                color: AppColors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: columnGap),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    course.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.livePanelTitle,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (metadata.isNotEmpty) ...[
                                    const SizedBox(height: 7),
                                    Text(
                                      metadata,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.startCaption,
                                      ),
                                    ),
                                  ],
                                  if (course.tags.isNotEmpty) ...[
                                    const Spacer(),
                                    const SizedBox(height: 5),
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          for (final (index, tag)
                                              in course.tags.indexed)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                left: index == 0 ? 0 : 3,
                                              ),
                                              child: _liveBadge(
                                                tag,
                                                tagColors[index %
                                                        tagColors.length]
                                                    .$1,
                                                tagColors[index %
                                                        tagColors.length]
                                                    .$2,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 2,
                      child: course.time.isEmpty
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                bottom: 16,
                              ),
                              child: Align(
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Assets.images.mine.zsFnAppointments.svg(
                                      width: 12,
                                      height: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        course.time,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.startCaption,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: columnGap),
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: openLive,
                        splashFactory: NoSplash.splashFactory,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 16),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text.rich(
                              TextSpan(
                                text: '进入课堂 ',
                                children: [
                                  TextSpan(
                                    text: '↗',
                                    style: TextStyle(
                                      color: AppColors.liveEntryArrow,
                                    ),
                                  ),
                                ],
                              ),
                              style: TextStyle(
                                color: AppColors.theme,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _liveBadge(String text, Color foreground, Color background) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: foreground.withValues(alpha: .22)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Text(text, style: TextStyle(color: foreground, fontSize: 10)),
        ),
      );

  Widget _buildLiveContent(List<_HomeLiveCourse> courses) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.liveIconBackground,
                border: Border.all(color: AppColors.liveIconBorder),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Assets.images.home.zsFnLive.svg(width: 20, height: 20),
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      '正在直播',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.livePanelTitle,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  _LiveWaveform(),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.liveIconBackground,
                border: Border.all(color: AppColors.liveIconBorder),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.coralOrange,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.coralOrange.withValues(alpha: .16),
                          spreadRadius: 1.5,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'LIVE',
                    style: TextStyle(
                      color: AppColors.coralOrange,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CarouselSlider.builder(
          itemCount: courses.length,
          itemBuilder: (context, index, realIndex) {
            final course = courses[index];
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: courses.length > 1 ? 6 : 0,
              ),
              child: _buildLiveCard(course),
            );
          },
          options: CarouselOptions(
            height: 140,
            viewportFraction: 1,
            enableInfiniteScroll: courses.length > 1,
            onPageChanged: (index, _) => setState(() => _liveIndex = index),
          ),
        ),
        if (courses.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              courses.length,
              (index) => Container(
                width: index == _liveIndex ? 14 : 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                decoration: BoxDecoration(
                  color: index == _liveIndex
                      ? AppColors.theme
                      : AppColors.paleBlue,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeBannerCarousel extends StatefulWidget {
  const _HomeBannerCarousel({required this.banners, required this.onTap});

  final List<_HomeBanner> banners;
  final ValueChanged<_HomeBanner> onTap;

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  int _currentIndex = 0;

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentIndex >= widget.banners.length) _currentIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _buildBanner(constraints.maxWidth * 0.49),
      ),
    );
  }

  Widget _buildBanner(double height) {
    if (widget.banners.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: height,
          color: AppColors.white.withValues(alpha: 0.8),
          alignment: Alignment.center,
          child: Icon(Icons.image_outlined, size: 42, color: AppColors.grayAAA),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          CarouselSlider.builder(
            itemCount: widget.banners.length,
            itemBuilder: (context, index, realIndex) {
              final banner = widget.banners[index];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onTap(banner),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox.expand(
                    child: MDNetImage(
                      imageUrl: banner.imageUrl,
                      fit: BoxFit.cover,
                      preserveImageAspectRatio: true,
                    ),
                  ),
                ),
              );
            },
            options: CarouselOptions(
              height: height,
              viewportFraction: 1,
              autoPlay: widget.banners.length > 1,
              autoPlayInterval: const Duration(seconds: 3),
              enableInfiniteScroll: widget.banners.length > 1,
              onPageChanged: (index, reason) {
                if (mounted) setState(() => _currentIndex = index);
              },
            ),
          ),
          if (widget.banners.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(widget.banners.length, (index) {
                  return Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.white.withValues(
                        alpha: index == _currentIndex ? 1 : 0.5,
                      ),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.onTap});

  final ValueChanged<String> onTap;

  static final _icons = {
    'gk': Assets.images.home.courseGk,
    'bs': Assets.images.home.courseBs,
    'ms': Assets.images.home.courseMs,
    'ydy': Assets.images.home.courseYdy,
    'zx': Assets.images.home.courseZx,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          for (final (type, title) in courseCardCategories)
            Expanded(
              child: InkWell(
                splashFactory: NoSplash.splashFactory,
                onTap: () => onTap(type),
                child: Column(
                  children: [
                    _icons[type]!.svg(width: 54, height: 54),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.title,
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.onAction,
  });

  final String title;
  final Widget icon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.bigTitle,
              ),
            ),
            const Spacer(),
            if (onAction != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAction,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Text(
                        '更多',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.content,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Assets.images.public.arrowRight.svg(
                        width: 14,
                        height: 14,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LiveWaveform extends StatefulWidget {
  const _LiveWaveform();

  @override
  State<_LiveWaveform> createState() => _LiveWaveformState();
}

class _LiveWaveformState extends State<_LiveWaveform>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _animation.stop();
      _animation.value = 0;
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            for (final (index, height) in const [4.0, 10.0, 7.0, 5.0].indexed)
              Container(
                width: 2,
                height:
                    height *
                    (0.8 +
                        0.2 * math.cos(_animation.value * 2 * math.pi - index)),
                decoration: BoxDecoration(
                  color: AppColors.liveWaveform,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeLiveCourse {
  _HomeLiveCourse.fromJson(Map<String, dynamic> json)
    : id = json.mdString('course_id') ?? json.mdStringOr('id'),
      type = json.mdString('course_type') ?? json.mdStringOr('type'),
      isPurchased = json.mdInt('is_buyed') == 1,
      sectionId = json.mdStringOr('zb_section_id'),
      sectionType = json.mdString('zb_type') ?? json.mdStringOr('type'),
      picture =
          json.mdString('img') ??
          json.mdString('photo') ??
          json.mdStringOr('picture'),
      title =
          json.mdString('name') ??
          json.mdString('title') ??
          json.mdStringOr('section_title'),
      teacher = json.mdStringOr('teacher_name'),
      hours = json.mdStringOr('keshi'),
      time = json.mdStringOr('zb_time').trim(),
      tags = switch (json['label_list'] ?? json['tag'] ?? json['tags']) {
        List values =>
          values
              .map<String>(
                (value) => switch (value) {
                  String label => label,
                  Map() => (value['name'] as Object?).mdToString(),
                  _ => '',
                },
              )
              .where((tag) => tag.isNotEmpty)
              .toList(),
        _ => const [],
      };

  final String id;
  final String type;
  final bool isPurchased;
  final String sectionId;
  final String sectionType;
  final String picture;
  final String title;
  final String teacher;
  final String hours;
  final String time;
  final List<String> tags;
}

class _HomeData {
  _HomeData.fromJson(Map<String, dynamic>? json)
    : banners = _items(
        json?['banner'] ?? json?['banner_list'] ?? json?['banners'],
      ).map(_HomeBanner.fromJson).toList(),
      hotCourses = _items(
        json?['rmk'] ?? json?['rq_course'] ?? json?['hotCourses'],
      ).map(CourseCardData.fromJson).toList(),
      liveCourses = _items(json?['live_list'])
          .map(_HomeLiveCourse.fromJson)
          .toList(),
      news = [
        for (final item in _items(json?['newsList']))
          (
            ArticleSummary({
              ...item,
              'cate_name': item['sub_cat_name'] ?? item['cate_name'],
              'date': item['time'] ?? item['date'],
            }),
            item.mdString('article_link') ??
                item.mdString('url') ??
                item.mdStringOr('link'),
          ),
      ];

  final List<_HomeBanner> banners;
  final List<CourseCardData> hotCourses;
  final List<_HomeLiveCourse> liveCourses;
  final List<(ArticleSummary, String)> news;
}

class _HomeBanner {
  _HomeBanner.fromJson(Map<String, dynamic> json)
    : imageUrl = json.mdStringOr('banner_url'),
      jumpType = json.mdStringOr('behavior_type'),
      jumpId = json.mdStringOr('behavior_id'),
      url = json.mdStringOr('link'),
      special = json.mdStringOr('special');

  final String imageUrl;
  final String jumpType;
  final String jumpId;
  final String url;
  final String special;
}

Iterable<Map<String, dynamic>> _items(Object? container) {
  final list = container is Map ? container['list'] : container;
  return list is List ? list.whereType<Map<String, dynamic>>() : const [];
}
