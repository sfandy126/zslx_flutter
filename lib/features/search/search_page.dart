import 'package:flutter/material.dart';

import '../../router/app_router.dart';
import '../../utils/utils.dart';
import '../../widgets/page_background.dart';
import '../../widgets/refresh_list_view.dart';
import '../article/article_card.dart';
import '../courses/course_card.dart' show courseCardCategories;
import '../courses/course_list_page.dart';

enum _Scope {
  all('全部'),
  quiz('题库'),
  news('资讯'),
  course('课程');

  const _Scope(this.label);
  final String label;
}

typedef _Hit = ({
  _Scope scope,
  Map<String, dynamic> row,
  bool first,
  bool last,
  int? total,
  bool more,
});

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  _Scope _scope = _Scope.all;
  Key _resultsKey = UniqueKey();
  String _keywords = '';

  List<Map<String, dynamic>> _popularArticles = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadPopularArticles();
    });
  }

  Future<void> _loadPopularArticles() async {
    MDTotast.showLoading();
    final result = await MDPost.sendApiSession(
      cmd: .cmdSearchRecomArticle,
      params: {'scene': 'search_hot'},
    ).whenComplete(MDTotast.hideLoading);
    if (!mounted) return;

    final data = result.data;
    final rows = data?['list'];
    if (!result.isSuccess || rows is! List) return;
    setState(() {
      _popularArticles = rows
          .whereType<Map>()
          .map(
            (row) => row.map((key, value) => MapEntry(key.toString(), value)),
          )
          .toList();
    });
  }

  Widget _buildPopularArticles() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
      children: [
        Text(
          '热门资讯',
          style: TextStyle(
            color: AppColors.bigTitle,
            fontSize: 18,
            fontWeight: .w700,
          ),
        ),
        const SizedBox(height: 10),
        for (final (index, article) in _popularArticles.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openArticle(ArticleSummary(article)),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: .start,
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightTheme,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${index + 1}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.theme,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          ArticleSummary(article).title,
                          style: TextStyle(
                            color: AppColors.title,
                            fontSize: 15,
                            fontWeight: .w500,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _search() {
    final keywords = _controller.text.trim();
    if (keywords.isEmpty) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _keywords = keywords;
      _scope = _Scope.all;
      _resultsKey = UniqueKey();
    });
  }

  void _select(_Scope scope) {
    if (_scope == scope) return;
    setState(() {
      _scope = scope;
      _resultsKey = UniqueKey();
    });
  }

  void _clearSearch() {
    _controller.clear();
    setState(() => _keywords = '');
  }

  Future<RefreshResult<_Hit>> _loadResults(int page) async {
    final scope = _scope;
    final result = await MDPost.sendApiSession(
      cmd: .cmdSearch,
      params: {
        'keywords': _keywords,
        'include_news': 1,
        'search_version': 2,
        'scope': scope.name,
        'page': page,
      },
    );
    if (!result.isSuccess) {
      return RefreshResult.failed(result.msg ?? '搜索失败，请重试');
    }
    final data = result.data ?? {};
    final all = scope == _Scope.all;
    final pageInfo = data.mdAs<Map<String, dynamic>>('page_info');
    final returnedPage = pageInfo?.mdInt('page');
    if (!all && returnedPage != null && returnedPage != page) {
      return RefreshResult.failed('搜索页码异常，请重试');
    }
    final hasMore = !all && (pageInfo?.mdBoolOr('has_more') ?? false);
    final hits = <_Hit>[];
    for (final type in all ? _Scope.values.skip(1) : [scope]) {
      final block = all ? data.mdAs<Map<String, dynamic>>(type.name) : data;
      if (block == null) continue;
      final total = block.mdInt('total');
      if (all && total == 0) continue;
      final list = block['list'];
      if (list is! List) {
        if (all || block.isEmpty) continue;
        return RefreshResult.failed('搜索结果数据格式错误');
      }
      final rows = list
          .whereType<Map<String, dynamic>>()
          .where(
            (row) =>
                row['result_type'] == null || row['result_type'] == type.name,
          )
          .toList();
      for (final (index, row) in rows.indexed) {
        hits.add((
          scope: type,
          row: row,
          first: page == 1 && index == 0,
          last: !hasMore && index == rows.length - 1,
          total: total,
          more: all && (total ?? 0) > rows.length,
        ));
      }
    }
    return RefreshResult.success(hits, noMore: !hasMore || hits.isEmpty);
  }

  Future<void> _openQuestion(String id) async {
    if (id.isEmpty) {
      MDTotast.error('题目编号缺失');
      return;
    }
    if (!MDUser.defualt.islogined) {
      await AppRouter.pushNamed(context, RouterNames.login);
      if (!mounted || !MDUser.defualt.islogined) return;
    }
    AppRouter.pushNamed<bool>(
      context,
      RouterNames.practiceSession,
      extra: {'mode': 'practice', 'source': 'direct', 'question_id': id},
    );
  }

  Widget _tabs() => Row(
    children: [
      for (final type in _Scope.values)
        Expanded(
          child: Semantics(
            selected: _scope == type,
            button: true,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              highlightColor: AppColors.transparent,
              onTap: () => _select(type),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Text(
                    type.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: type == _scope
                          ? FontWeight.w700
                          : FontWeight.normal,
                      color: type == _scope
                          ? AppColors.theme
                          : AppColors.practiceMuted,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: 18,
                    height: 3,
                    decoration: BoxDecoration(
                      color: type == _scope
                          ? AppColors.theme
                          : AppColors.transparent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  Widget _resultCard(_Hit hit) {
    const radius = Radius.circular(18);
    return Container(
      margin: EdgeInsets.only(bottom: hit.last ? 14 : 0),
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(
          top: hit.first ? radius : Radius.zero,
          bottom: hit.last ? radius : Radius.zero,
        ),
      ),
      child: Column(
        children: [
          if (hit.first)
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  Text(
                    hit.scope.label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.practiceInk,
                    ),
                  ),
                  const SizedBox(width: 7),
                  if (hit.total != null)
                    Text(
                      '${hit.total} 条',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.practiceMuted,
                      ),
                    ),
                  const Spacer(),
                  if (hit.more)
                    TextButton(
                      onPressed: () => _select(hit.scope),
                      style: TextButton.styleFrom(
                        splashFactory: NoSplash.splashFactory,
                        foregroundColor: AppColors.theme,
                        overlayColor: AppColors.transparent,
                        padding: EdgeInsets.zero,
                      ),
                      child: const Row(
                        children: [
                          Text('查看更多', style: TextStyle(fontSize: 12)),
                          Icon(Icons.chevron_right, size: 16),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const Divider(height: 1, color: AppColors.liveCardBorder),
          _resultRow(hit),
        ],
      ),
    );
  }

  Widget _resultText(
    String value, {
    required bool quiz,
    bool metadata = false,
  }) {
    final maxLines = metadata ? 1 : 2;
    final style = metadata
        ? const TextStyle(color: AppColors.practiceMuted, fontSize: 11)
        : const TextStyle(
            color: AppColors.practiceInk,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.55,
          );
    final matches = metadata && !quiz
        ? const <RegExpMatch>[]
        : RegExp(
            RegExp.escape(_keywords),
            caseSensitive: false,
          ).allMatches(value);
    final first = matches.firstOrNull;
    if (first == null) {
      return Text(
        value,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }

    Widget highlighted({bool trimStart = false}) {
      final spans = <TextSpan>[];
      if (trimStart) spans.add(const TextSpan(text: '…'));
      var start = trimStart ? first.start : 0;
      for (final match in matches) {
        if (match.start > start) {
          spans.add(TextSpan(text: value.substring(start, match.start)));
        }
        spans.add(
          TextSpan(
            text: match.group(0),
            style: TextStyle(color: AppColors.theme),
          ),
        );
        start = match.end;
        if (!quiz) break;
      }
      if (start < value.length) {
        spans.add(TextSpan(text: value.substring(start)));
      }
      return Text.rich(
        TextSpan(children: spans),
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        semanticsLabel: value,
      );
    }

    if (!quiz || first.start == 0) return highlighted();
    // 长题干或分类路径的命中词可能被省略号遮住，按实际可用宽度判断。
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text:
                "${value.substring(0, first.end)}${first.end < value.length ? '…' : ''}",
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: maxLines,
        )..layout(maxWidth: constraints.maxWidth);
        final clipped = painter.didExceedMaxLines;
        painter.dispose();
        return highlighted(trimStart: clipped);
      },
    );
  }

  Widget _resultRow(_Hit hit) {
    final row = hit.row;
    final title = row.mdStringOr('title');
    final String tag;
    final List<String> meta;
    final VoidCallback open;
    Widget? image;
    Color foreground = AppColors.theme, background = AppColors.lightTheme;
    switch (hit.scope) {
      case _Scope.quiz:
        tag =
            const {
              'single': '单选题',
              'multi': '多选题',
              'judge': '判断题',
            }[row['kind']] ??
            '试题';
        meta = [row.mdStringOr('category_path')];
        final url = row.mdStringOr('icon_url');
        if (url.isNotEmpty) {
          image = MDNetImage(
            imageUrl: url,
            width: 34,
            height: 34,
            fit: BoxFit.contain,
          );
        }
        open = () => _openQuestion(row.mdStringOr('question_id'));
      case _Scope.news:
        final article = ArticleSummary(row);
        tag = article.category.isEmpty
            ? row.mdStringOr('cat_name', '资讯')
            : article.category;
        foreground = AppColors.practiceStudy;
        background = AppColors.practiceHintBackground;
        meta = [
          article.date,
          if (article.views.isNotEmpty) '${article.views}浏览',
        ];
        open = () => _openArticle(article);
      case _Scope.course:
        final course = CourseItem.fromJson(row);
        tag =
            courseCardCategories
                .where((v) => v.$1 == course.type)
                .firstOrNull
                ?.$2 ??
            '课程';
        foreground = AppColors.goldenOrange;
        background = AppColors.paleOrange;
        meta = [
          if (course.hours.isNotEmpty) '${course.hours}课时',
          if (course.money.isNotEmpty)
            double.tryParse(course.money) == 0 ? '免费' : '¥${course.money}',
        ];
        if (course.picture.isNotEmpty) {
          image = MDNetImage(
            imageUrl: course.picture,
            width: 72,
            height: 45,
            borderRadius: BorderRadius.circular(7),
          );
        }
        open = () => _openCourse(course);
      case _Scope.all:
        throw StateError('搜索结果缺少分类');
    }
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        onTap: open,
        splashFactory: NoSplash.splashFactory,
        highlightColor: AppColors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              if (image != null) ...[image, const SizedBox(width: 10)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _resultText(title, quiz: hit.scope == _Scope.quiz),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Flexible(
                          flex: hit.scope == _Scope.news ? 2 : 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: background,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              tag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: foreground, fontSize: 11),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          flex: 3,
                          child: _resultText(
                            meta.where((v) => v.isNotEmpty).join('  '),
                            quiz: hit.scope == _Scope.quiz,
                            metadata: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: AppColors.practiceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCourse(CourseItem course) {
    if (course.id.isEmpty || course.type.isEmpty) {
      MDTotast.error('暂无课程详情');
      return;
    }
    AppRouter.pushNamed<void>(
      context,
      RouterNames.courseDetail,
      queryParameters: {'type': course.type, 'id': course.id},
    );
  }

  void _openArticle(ArticleSummary article) {
    var uri = Uri.tryParse(article.url);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      if ((int.tryParse(article.id) ?? 0) <= 0) {
        MDTotast.error('资讯地址无效');
        return;
      }
      uri = Uri.https('www.zhuoshilx.com', '/detail.html', {'id': article.id});
    }
    AppRouter.pushNamed<void>(
      context,
      RouterNames.articleDetail,
      queryParameters: {
        'url': uri.toString(),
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
          child: Column(
            children: [
              SizedBox(
                height: kToolbarHeight,
                child: MDAppBar(
                  title: _keywords.isEmpty ? '综合搜索' : '搜索结果',
                  centerTitle: false,
                  backgroundColor: AppColors.transparent,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        style: const TextStyle(fontSize: 14),
                        controller: _controller,
                        focusNode: _focusNode,
                        onTapOutside: (_) => _focusNode.unfocus(),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _search(),
                        decoration: InputDecoration(
                          isDense: true,
                          constraints: const BoxConstraints(minHeight: 42),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 36,
                          ),
                          suffixIconConstraints: const BoxConstraints(
                            maxHeight: 42,
                          ),
                          prefixIcon: Icon(
                            size: 17,
                            Icons.search,
                            color: AppColors.bigTitle,
                          ),
                          suffixIcon: TextFieldTapRegion(
                            child: ListenableBuilder(
                              listenable: Listenable.merge([
                                _controller,
                                _focusNode,
                              ]),
                              builder: (context, _) {
                                if (!_focusNode.hasFocus ||
                                    _controller.text.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return IconButton(
                                  tooltip: '清空搜索',
                                  onPressed: _clearSearch,
                                  icon: Icon(
                                    Icons.cancel_outlined,
                                    color: AppColors.content,
                                    size: 16,
                                  ),
                                  style: IconButton.styleFrom(
                                    splashFactory: NoSplash.splashFactory,
                                  ),
                                );
                              },
                            ),
                          ),
                          hintText: '搜索题目、资讯、课程',
                          filled: true,
                          fillColor: AppColors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: AppColors.border),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: AppColors.theme),
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _search,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(60, 42),
                        overlayColor: AppColors.transparent,
                        backgroundColor: AppColors.theme,
                        splashFactory: NoSplash.splashFactory,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('搜索'),
                    ),
                  ],
                ),
              ),
              if (_keywords.isNotEmpty) ...[
                _tabs(),
                Expanded(
                  child: RefreshListView<_Hit>(
                    key: _resultsKey,
                    onData: _loadResults,
                    enableLoadMore: _scope != _Scope.all,
                    emptyText: '没有匹配内容，换一个关键词试试',
                    padding: const EdgeInsets.fromLTRB(18, 15, 18, 16),
                    itemBuilder: (_, hit, _) => _resultCard(hit),
                  ),
                ),
              ] else if (_popularArticles.isNotEmpty)
                Expanded(child: _buildPopularArticles()),
            ],
          ),
        ),
      ),
    );
  }
}
