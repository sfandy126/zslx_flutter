import '../../utils/utils.dart';
import '../share/share.dart';
import '../web/web_page.dart';

class ArticleDetailPage extends WebPage {
  ArticleDetailPage({
    super.key,
    required super.url,
    this.special,
    this.id,
  }) : super(
         shareType: WebShareType.custom,
         shareData: _loadShareData(special, id),
       );

  final String? special;
  final String? id;

  @override
  bool shouldShowShare({MDShareData? data, bool dataLoaded = false}) =>
      shareType != null &&
      type == WebType.url &&
      url.trim().isNotEmpty &&
      dataLoaded &&
      (data?.link?.trim().isNotEmpty ?? false);

  static Future<MDShareData> _loadShareData(
    String? special,
    String? id,
  ) async {
    Map<String, dynamic>? details;
    try {
      final result = await MDPost.sendApiSession(
        cmd: .articleNewsDetail,
        params: {
          'special': special?.trim() ?? '',
          'news_id': id?.trim() ?? '',
        },
      );
      if (result.isSuccess) details = result.data;
    } catch (error) {
      Utils.log('Article share details load failed: $error');
    }

    return MDShareData(
      title: details?.mdString('title'),
      text: details?.mdString('share_content'),
      link: details?.mdString('article_link'),
      tools: const [.copyLink],
    );
  }
}
