import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:zslx_flutter/gen/assets.gen.dart';

class MDNetImage extends StatelessWidget {
  const MDNetImage({
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.preserveImageAspectRatio = false,
    this.borderRadius = BorderRadius.zero,
    this.fallback,
    this.isAvatar = false,
    super.key,
  });

  static const _placeholderColor = Color(0xFFF8F8F8);

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool preserveImageAspectRatio;
  final BorderRadiusGeometry borderRadius;
  final Widget? fallback;
  final bool isAvatar;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl.trim();
    final placeholder =
        fallback ??
        (isAvatar
            ? Assets.images.mine.defaultProfile.svg()
            : const ColoredBox(color: _placeholderColor));
    if (Uri.tryParse(url)?.path.toLowerCase().endsWith('.svg') == true) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: SvgPicture.network(
          url,
          width: width,
          height: height,
          fit: fit,
          placeholderBuilder: (_) => placeholder,
          errorBuilder: (_, _, _) => placeholder,
        ),
      );
    }

    final image = url.isEmpty
        ? SizedBox(width: width, height: height, child: placeholder)
        : LayoutBuilder(
            builder: (context, constraints) {
              final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
              int? cacheDimension(double dimension) =>
                  dimension.isFinite && dimension > 0
                  ? (dimension * devicePixelRatio).round()
                  : null;

              return CachedNetworkImage(
                imageUrl: url,
                width: width,
                height: height,
                fit: fit,
                memCacheWidth: cacheDimension(width ?? constraints.maxWidth),
                // A single decode dimension keeps the source aspect ratio.
                memCacheHeight: preserveImageAspectRatio
                    ? null
                    : cacheDimension(height ?? constraints.maxHeight),
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                disablePlaceholderOnCacheHit: false,
                placeholder: (context, url) => placeholder,
                errorBuilder: (context, error, stackTrace) => placeholder,
              );
            },
          );

    return ClipRRect(borderRadius: borderRadius, child: image);
  }
}
