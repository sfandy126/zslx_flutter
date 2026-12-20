part of 'practice_session_page.dart';

/// 题干和解析共用一个按文档顺序排列的图片预览列表。
class _QuestionGallery {
  _QuestionGallery(String question, String feedback)
    : stem = parseFragment(question),
      analysis = parseFragment(feedback) {
    for (final fragment in [stem, analysis]) {
      for (final image in fragment.querySelectorAll('img')) {
        final url = image.attributes['src']?.trim() ?? '';
        if (url.isNotEmpty) {
          indices[image] = urls.length;
          urls.add(url);
        }
      }
    }
  }

  final dom.DocumentFragment stem, analysis;
  final urls = <String>[];
  final indices = <dom.Element, int>{};

  Widget content(BuildContext context, {int? number}) {
    final widgets = <Widget>[];
    final spans = <InlineSpan>[];
    if (number != null) {
      spans.add(
        TextSpan(
          text: '$number. ',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
    void flush() {
      if (spans.isEmpty) return;
      widgets.add(
        Text.rich(
          TextSpan(children: List.of(spans)),
          style: TextStyle(
            color: _ink,
            fontSize: number == null ? 14 : 16,
            height: 1.75,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
      spans.clear();
    }

    void visit(dom.Node node, TextStyle style) {
      if (node is dom.Text) {
        if (node.parentNode is dom.DocumentFragment &&
            node.data.trim().isEmpty) {
          return;
        }
        spans.add(TextSpan(text: node.data, style: style));
        return;
      }
      if (node is! dom.Element) return;
      final tag = node.localName;
      if (tag == 'script' || tag == 'style') return;
      if (tag == 'img') {
        final index = indices[node];
        if (index == null) return;
        flush();
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: InkWell(
              onTap: () => MDImagePreview.show(
                context,
                sources: urls,
                initialIndex: index,
              ),
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(
                      minHeight: 48,
                      maxHeight: 280,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.liveCardBorder),
                    ),
                    child: MDNetImage(
                      imageUrl: urls[index],
                      fit: BoxFit.contain,
                      preserveImageAspectRatio: true,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _ink.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Icon(
                      Icons.open_in_full,
                      size: 15,
                      color: AppColors.white,
                      semanticLabel: number == null ? '放大查看解析图' : '放大查看题干图',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return;
      }
      if (tag == 'br') spans.add(const TextSpan(text: '\n'));
      final next = switch (tag) {
        'b' || 'strong' => style.copyWith(fontWeight: FontWeight.bold),
        'u' => style.copyWith(decoration: TextDecoration.underline),
        _ => style,
      };
      for (final child in node.nodes) {
        visit(child, next);
      }
      if (tag == 'td') spans.add(const TextSpan(text: '  '));
      if (const {'p', 'li', 'div', 'tr'}.contains(tag)) flush();
    }

    for (final node in (number == null ? analysis : stem).nodes) {
      visit(node, const TextStyle());
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }
}
