import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import '../../router/app_router.dart';
import '../share/share.dart';
import '../web/web_page.dart';

class ArticleDetailPage extends WebPage {
  factory ArticleDetailPage({
    Key? key,
    required String url,
    String? special,
    String? id,
  }) {
    final normalizedSpecial = special?.trim() ?? '';
    final articleSpecial = normalizedSpecial.isEmpty
        ? 'news'
        : normalizedSpecial;
    final details = _loadDetails(articleSpecial, id);
    return ArticleDetailPage._(
      key: key,
      url: url,
      special: articleSpecial,
      id: id,
      details: details,
    );
  }

  ArticleDetailPage._({
    super.key,
    required super.url,
    required this.special,
    required this.id,
    required Future<_ArticleDetails> details,
  }) : _details = details,
       super(
         shareType: WebShareType.custom,
         shareData: details.then((value) => value.shareData),
       );

  final String special;
  final String? id;
  final Future<_ArticleDetails> _details;

  @override
  List<Widget> get leadingActions => [
    _ArticleFavoriteButton(special: special, id: id, details: _details),
  ];

  @override
  bool shouldShowShare({MDShareData? data, bool dataLoaded = false}) =>
      shareType != null &&
      type == WebType.url &&
      url.trim().isNotEmpty &&
      dataLoaded &&
      (data?.link?.trim().isNotEmpty ?? false);

  static Future<_ArticleDetails> _loadDetails(
    String special,
    String? id,
  ) async {
    Map<String, dynamic>? details;
    try {
      final result = await MDPost.sendApiSession(
        cmd: .cmdArticleNewsDetail,
        params: {'special': special, 'news_id': id?.trim() ?? ''},
      );
      if (result.isSuccess) details = result.data;
    } catch (error) {
      Utils.log('Article share details load failed: $error');
    }

    return _ArticleDetails(
      shareData: MDShareData(
        title: details?.mdString('title'),
        text: details?.mdString('share_content'),
        link: details?.mdString('article_link'),
        tools: const [.copyLink],
      ),
      isFavorite: details?.mdInt('is_collect') == 1,
    );
  }
}

class _ArticleDetails {
  const _ArticleDetails({required this.shareData, required this.isFavorite});

  final MDShareData shareData;
  final bool isFavorite;
}

class _ArticleFavoriteButton extends StatefulWidget {
  const _ArticleFavoriteButton({
    required this.special,
    required this.id,
    required this.details,
  });

  final String special;
  final String? id;
  final Future<_ArticleDetails> details;

  @override
  State<_ArticleFavoriteButton> createState() => _ArticleFavoriteButtonState();
}

class _ArticleFavoriteButtonState extends State<_ArticleFavoriteButton> {
  bool _isFavorite = false;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final details = await widget.details;
      if (!mounted) return;
      setState(() {
        _isFavorite = details.isFavorite;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    if (!MDUser.defualt.islogined) {
      await AppRouter.pushNamed<void>(context, RouterNames.login);
      if (!mounted || !MDUser.defualt.islogined) return;
    }
    setState(() => _busy = true);
    MDTotast.showLoading();
    try {
      final result = await MDPost.sendApiSession(
        cmd: .cmdArticleFavorite,
        params: {'special': widget.special, 'id': widget.id ?? ''},
      );
      if (!mounted) return;
      if (!result.isSuccess) {
        MDTotast.error(result.msg ?? '收藏操作失败');
        return;
      }
      setState(() => _isFavorite = !_isFavorite);
      MDTotast.success(result.msg ?? '操作成功');
    } catch (error) {
      Utils.log('Article favorite failed: $error');
      if (mounted) MDTotast.error('收藏操作失败，请稍后重试');
    } finally {
      MDTotast.hideLoading();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _isFavorite ? '取消收藏' : '收藏文章',
    onPressed: _loaded && !_busy ? _toggle : null,
    icon:
        (_isFavorite
                ? Assets.images.public.zsfavorited
                : Assets.images.public.zsfavorite)
            .svg(width: 24, height: 24),
  );
}
