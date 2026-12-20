import 'package:zslx_flutter/router/wx_mini.dart';

import '../features/cache/cache_data.dart';
import '../features/cache/cache_sets_page.dart';
import '../features/cache/cache_end_page.dart';
import '../features/cache/cache_state_page.dart';

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/article/article_detail_page.dart';
import '../features/article/article_filters_page.dart';
import '../features/courses/course_detail_page.dart';
import '../features/courses/course_cache_page.dart';
import '../features/courses/course_files_page.dart';
import '../features/courses/course_filesets_page.dart';
import '../features/courses/course_folder_page.dart';
import '../features/courses/course_ios_orderlist_page.dart';
import '../features/courses/course_ios_orderpay_page.dart';
import '../features/courses/course_list_page.dart';
import '../features/courses/course_orderconfirm_page.dart';
import '../features/courses/course_orderlist_page.dart';
import '../features/courses/course_orderpay_page.dart';
import '../features/courses/course_prebook_list_page.dart';
import '../features/courses/course_prebook_page.dart';
import '../features/courses/course_prebook_record_page.dart';
import '../features/courses/course_task_list_page.dart';
import '../features/courses/course_task_edit_page.dart';
import '../features/courses/course_search_page.dart';
import '../features/courses/course_history_page.dart';
import '../features/logins/bind_page.dart';
import '../features/logins/favorites_page.dart';
import '../features/logins/forgot_page.dart';
import '../features/logins/info_page.dart';
import '../features/logins/login_page.dart';
import '../features/logins/nick_page.dart';
import '../features/logins/off_page.dart';
import '../features/logins/passward_page.dart';
import '../features/logins/safe_page.dart';
import '../features/search/search_page.dart';
import '../features/settings/feedback_page.dart';
import '../features/settings/about_page.dart';
import '../features/settings/setup_page.dart';
import '../features/starts/start_page.dart';
import '../features/practice/practice_error_page.dart';
import '../features/practice/practice_favorite_page.dart';
import '../features/practice/practice_history_page.dart';
import '../features/practice/practice_session_page.dart';
import '../features/starts/tabbar_page.dart';
import '../features/video/video_page.dart';
import '../features/wallet/wallet_order.dart';
import '../features/wallet/wallet_page.dart';
import '../features/web/web_page.dart';
import 'not_found_page.dart';

enum RouterNames {
  home,
  main,
  practiceSession,
  practiceHistory,
  practiceError,
  practiceFavorite,
  login,
  forgotPassword,
  info,
  safe,
  nick,
  bind,
  off,
  passward,
  courseList,
  courseSearch,
  courseDetail,
  cacheSets,
  cacheEnd,
  cacheState,
  courseCache,
  courseFolder,
  courseFiles,
  courseFilesets,
  courseTaskList,
  courseTaskEdit,
  coursePrebookList,
  coursePrebookRecords,
  coursePrebook,
  courseIosPay,
  courseOrderConfirm,
  courseOrderPay,
  courseOrderList,
  courseIosOrderList,
  learnHistory,
  favorites,
  articleFilters,
  articleDetail,
  search,
  video,
  feedback,
  web,
  setup,
  wallet,
  walletOrder,
  about,
  mini;

  String get routeName => name;
}

class AppRouter {
  static Future<T?> pushNamed<T>(
    BuildContext context,
    RouterNames name, {
    Map<String, String> queryParameters = const {},
    Object? extra,
  }) {
    if (name == RouterNames.mini) {
      final wxId = queryParameters['wx_id'] ?? '';
      final wxPath = queryParameters['wx_path'] ?? '';
      WxMini.openWxMini(wxId, wxPath);
      return Future.value(null);
    }
    return GoRouter.of(context).pushNamed<T>(
      name.routeName,
      queryParameters: queryParameters,
      extra: extra,
    );
  }

  static void pop<T>(BuildContext context, [T? result]) {
    GoRouter.of(context).pop(result);
  }

  static bool maybePop<T>(BuildContext context, [T? result]) {
    final router = GoRouter.of(context);
    if (!router.canPop()) return false;
    router.pop(result);
    return true;
  }

  /// 返回上一页，并跳过路由栈中连续的订单确认页、待支付页
  ///
  /// 支付成功进入订单列表后，返回时不再回到待支付、订单确认页
  static void popOrderFlow(BuildContext context) {
    final router = GoRouter.of(context);
    if (!router.canPop()) return;
    final skipNames = {
      RouterNames.courseOrderConfirm.routeName,
      RouterNames.courseOrderPay.routeName,
    };
    final matches = router.routerDelegate.currentConfiguration.matches;
    var count = 1; // 当前页面本身
    for (final match in matches.reversed.skip(1)) {
      final route = match.route;
      if (route is! GoRoute || !skipNames.contains(route.name)) break;
      count++;
    }
    for (var index = 0; index < count; index++) {
      if (!router.canPop()) return;
      router.pop();
    }
  }

  static void goNamed(
    BuildContext context,
    RouterNames name, {
    Map<String, String> queryParameters = const {},
  }) {
    GoRouter.of(context)
        .goNamed(name.routeName, queryParameters: queryParameters);
  }

  static final GoRouter router = GoRouter(
    // 未匹配到任何路由时统一进入 404 页面
    errorBuilder: (context, state) => const NotFoundPage(),
    routes: [
      GoRoute(
        path: '/',
        name: RouterNames.home.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const StartPage()),
      ),
      GoRoute(
        path: '/main',
        name: RouterNames.main.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const TabbarPage()),
      ),
      GoRoute(
        path: '/practice/list',
        name: RouterNames.practiceHistory.routeName,
        pageBuilder: (_, state) => _platformPage(
          key: state.pageKey,
          child: const PracticeHistoryPage(),
        ),
      ),
      GoRoute(
        path: '/practice/wrong',
        name: RouterNames.practiceError.routeName,
        pageBuilder: (_, state) => _platformPage(
          key: state.pageKey,
          child: PracticeErrorPage(
            study: state.uri.queryParameters['mode'] == 'study',
          ),
        ),
      ),
      GoRoute(
        path: '/practice/favorite',
        name: RouterNames.practiceFavorite.routeName,
        pageBuilder: (_, state) => _platformPage(
          key: state.pageKey,
          child: PracticeFavoritePage(
            study: state.uri.queryParameters['mode'] == 'study',
          ),
        ),
      ),
      GoRoute(
        path: '/practice/session',
        name: RouterNames.practiceSession.routeName,
        pageBuilder: (_, state) => _platformPage(
          key: state.pageKey,
          child: PracticeSessionPage(
            params: state.extra as Map<String, dynamic>,
          ),
        ),
      ),
      GoRoute(
        path: '/login',
        name: RouterNames.login.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const LoginPage()),
      ),
      GoRoute(
        path: '/forgot-password',
        name: RouterNames.forgotPassword.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const ForgotPage()),
      ),
      GoRoute(
        path: '/info',
        name: RouterNames.info.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const InfoPage()),
      ),
      GoRoute(
        path: '/safe',
        name: RouterNames.safe.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const SafePage()),
      ),
      GoRoute(
        path: '/nick',
        name: RouterNames.nick.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const NickPage()),
      ),
      GoRoute(
        path: '/bind',
        name: RouterNames.bind.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: BindPage(
            token: state.uri.queryParameters['token'],
            userId: state.uri.queryParameters['userId'],
          ),
        ),
      ),
      GoRoute(
        path: '/off',
        name: RouterNames.off.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const OffPage()),
      ),
      GoRoute(
        path: '/passward',
        name: RouterNames.passward.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const PasswardPage()),
      ),
      GoRoute(
        path: '/course-list',
        name: RouterNames.courseList.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseListPage(
            initialType: state.uri.queryParameters['type'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-search',
        name: RouterNames.courseSearch.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const CourseSearchPage()),
      ),
      GoRoute(
        path: '/course-detail',
        name: RouterNames.courseDetail.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseDetailPage(
            id: state.uri.queryParameters['id'] ?? '',
            type: state.uri.queryParameters['type'] ?? '',
            orderId: state.uri.queryParameters['orderId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/cache-sets',
        name: RouterNames.cacheSets.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CacheSetsPage(
            type: state.uri.queryParameters['type'] == 'playback'
                ? CacheType.playback
                : CacheType.video,
          ),
        ),
      ),
      GoRoute(
        path: '/cache-end',
        name: RouterNames.cacheEnd.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CacheEndPage(
            type: state.uri.queryParameters['type'] == 'playback'
                ? CacheType.playback
                : CacheType.video,
            courseId: state.uri.queryParameters['courseId'] ?? '',
            courseType: state.uri.queryParameters['courseType'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/cache-state',
        name: RouterNames.cacheState.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CacheStatePage(
            type: state.uri.queryParameters['type'] == 'playback'
                ? CacheType.playback
                : CacheType.video,
          ),
        ),
      ),
      GoRoute(
        path: '/course-cache',
        name: RouterNames.courseCache.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: state.extra is CourseCacheArguments
              ? CourseCachePage(arguments: state.extra as CourseCacheArguments)
              : const NotFoundPage(),
        ),
      ),
      GoRoute(
        path: '/course-folder',
        name: RouterNames.courseFolder.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseFolderPage(
            courseId: state.uri.queryParameters['courseId'] ?? '',
            courseType: state.uri.queryParameters['courseType'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-files',
        name: RouterNames.courseFiles.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseFilesPage(
            folderId: state.uri.queryParameters['folderId'] ?? '',
            folderName: state.uri.queryParameters['folderName'] ?? '',
            courseId: state.uri.queryParameters['courseId'] ?? '',
            courseType: state.uri.queryParameters['courseType'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-filesets',
        name: RouterNames.courseFilesets.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: const CourseFilesetsPage(),
        ),
      ),
      GoRoute(
        path: '/course-task-list',
        name: RouterNames.courseTaskList.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseTaskListPage(
            courseType: state.uri.queryParameters['courseType'] ?? '',
            sectionId: state.uri.queryParameters['sectionId'] ?? '',
            workId: state.uri.queryParameters['workId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-task-edit',
        name: RouterNames.courseTaskEdit.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseTaskEditPage(
            courseType: state.uri.queryParameters['courseType'] ?? '',
            sectionId: state.uri.queryParameters['sectionId'] ?? '',
            workId: state.uri.queryParameters['workId'] ?? '',
            logId: state.uri.queryParameters['logId'] ?? '',
            validate: state.uri.queryParameters['validate'] ?? '',
            bjTime: state.uri.queryParameters['bjTime'] ?? '',
            fileName: state.uri.queryParameters['fileName'] ?? '',
            fileUrl: state.uri.queryParameters['fileUrl'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-prebook-list',
        name: RouterNames.coursePrebookList.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: const CoursePrebookListPage(),
        ),
      ),
      GoRoute(
        path: '/course-prebook-records',
        name: RouterNames.coursePrebookRecords.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: const CoursePrebookRecordPage(),
        ),
      ),
      GoRoute(
        path: '/course-prebook',
        name: RouterNames.coursePrebook.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CoursePrebookPage(
            id: state.uri.queryParameters['id'] ?? '',
            orderId: state.uri.queryParameters['orderId'] ?? '',
            name: state.uri.queryParameters['name'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-iospay',
        name: RouterNames.courseIosPay.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseIosPayPage(
            type: state.uri.queryParameters['type'] ?? '',
            id: state.uri.queryParameters['id'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-order-list',
        name: RouterNames.courseOrderList.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: Platform.isIOS
              ? const CourseIosOrderListPage()
              : const CourseOrderListPage(),
        ),
      ),
      GoRoute(
        path: '/course-order-confirm',
        name: RouterNames.courseOrderConfirm.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseOrderConfirmPage(
            type: state.uri.queryParameters['type'] ?? '',
            id: state.uri.queryParameters['id'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/course-order-pay',
        name: RouterNames.courseOrderPay.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: CourseOrderPayPage(
            orderId: state.uri.queryParameters['orderId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/video',
        name: RouterNames.video.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: VideoPage(
            url: state.uri.queryParameters['url'] ?? '',
            title: state.uri.queryParameters['title'] ?? '',
            courseTitle: state.uri.queryParameters['courseTitle'] ?? '',
            cover: state.uri.queryParameters['cover'] ?? '',
            courseId: state.uri.queryParameters['courseId'] ?? '',
            courseType: state.uri.queryParameters['courseType'] ?? '',
            sectionId: state.uri.queryParameters['sectionId'] ?? '',
            sectionType: state.uri.queryParameters['sectionType'] ?? '',
            sectionCourseId: state.uri.queryParameters['sectionCourseId'] ?? '',
            seekTime:
                int.tryParse(state.uri.queryParameters['seekTime'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/learn-history',
        name: RouterNames.learnHistory.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const CourseHistoryPage()),
      ),
      GoRoute(
        path: '/favorites',
        name: RouterNames.favorites.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: FavoritesPage(
            initialCategory: state.uri.queryParameters['cate_id'] == '1'
                ? 1
                : 2,
          ),
        ),
      ),
      GoRoute(
        path: '/search',
        name: RouterNames.search.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const SearchPage()),
      ),
      GoRoute(
        path: '/article-detail',
        name: RouterNames.articleDetail.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: ArticleDetailPage(
            url: state.uri.queryParameters['url'] ?? '',
            special: state.uri.queryParameters['special'],
            id: state.uri.queryParameters['id'],
          ),
        ),
      ),
      GoRoute(
        path: '/article-filters',
        name: RouterNames.articleFilters.routeName,
        pageBuilder: (context, state) => _platformPage(
          key: state.pageKey,
          child: ArticleFiltersPage(
            mode: switch (state.uri.queryParameters['mode']) {
              'province' => .province,
              'year' => .year,
              _ => .all,
            },
            initial: state.extra is ArticleFilters
                ? state.extra as ArticleFilters
                : const ArticleFilters(),
          ),
        ),
      ),
      GoRoute(
        path: '/feedback',
        name: RouterNames.feedback.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const FeedbackPage()),
      ),
      GoRoute(
        path: '/setup',
        name: RouterNames.setup.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const SetupPage()),
      ),
      GoRoute(
        path: '/wallet',
        name: RouterNames.wallet.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const WalletPage()),
      ),
      GoRoute(
        path: '/wallet-order',
        name: RouterNames.walletOrder.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const WalletOrderPage()),
      ),
      GoRoute(
        path: '/about',
        name: RouterNames.about.routeName,
        pageBuilder: (context, state) =>
            _platformPage(key: state.pageKey, child: const AboutPage()),
      ),
      GoRoute(
        path: '/web',
        name: RouterNames.web.routeName,
        pageBuilder: (context, state) {
          final extra = state.extra is Map
              ? (state.extra as Map).map(
                  (key, value) => MapEntry(key.toString(), value),
                )
              : const <String, dynamic>{};
          final typeName = extra['type']?.toString();
          return _platformPage(
            key: state.pageKey,
            child: WebPage(
              url:
                  extra['url']?.toString() ??
                  state.uri.queryParameters['url'] ??
                  '',
              title: extra['title']?.toString() ?? '',
              type: typeName == 'html' ? WebType.html : WebType.url,
              disableFd: state.uri.queryParameters['disableFd'] == 'true',
              shareType: WebShareType.values
                  .asNameMap()[state.uri.queryParameters['shareType']],
            ),
          );
        },
      ),
    ],
  );

  static Page<T> _platformPage<T>({
    required LocalKey key,
    required Widget child,
  }) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _NoBackGestureCupertinoPage<T>(key: key, child: child);
    }
    return MaterialPage<T>(key: key, child: child);
  }
}

class _NoBackGestureCupertinoPage<T> extends Page<T> {
  const _NoBackGestureCupertinoPage({required super.key, required this.child});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) {
    return _NoBackGestureCupertinoPageRoute<T>(
      settings: this,
      builder: (_) => child,
    );
  }
}

class _NoBackGestureCupertinoPageRoute<T> extends CupertinoPageRoute<T> {
  _NoBackGestureCupertinoPageRoute({
    required super.builder,
    required super.settings,
  });

  @override
  bool get popGestureEnabled => false;
}
