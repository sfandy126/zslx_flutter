import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';

import '../utils/utils.dart';
import '../router/app_router.dart';

class BannerData {
  BannerData.fromJson(Map<String, dynamic> json)
    : imageUrl = json.mdStringOr('banner_url'),
      jumpType = json.mdStringOr('behavior_type'),
      jumpId = json.mdStringOr('behavior_id'),
      url = json.mdStringOr('link'),
      special = json.mdStringOr('special'),
      wxId = json.mdStringOr('wx_id'),
      wxPath = json.mdStringOr('wx_path');

  final String imageUrl;
  final String jumpType;
  final String jumpId;
  final String url;
  final String special;
  final String wxId;
  final String wxPath;
}

class BannerWidget extends StatefulWidget {
  const BannerWidget({required this.banners, super.key});

  final List<BannerData> banners;

  @override
  State<BannerWidget> createState() => _BannerWidgetState();
}

class _BannerWidgetState extends State<BannerWidget> {
  int _currentIndex = 0;

  void _openBanner(BannerData banner) {
    if ({'gk', 'bs', 'ms', 'ydy', 'zx'}.contains(banner.jumpType)) {
      if (banner.jumpId.isEmpty) return;
      AppRouter.pushNamed<void>(
        context,
        RouterNames.courseDetail,
        queryParameters: {'id': banner.jumpId, 'type': banner.jumpType},
      );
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
    } else if (banner.jumpType == 'mini') {
      AppRouter.pushNamed<void>(
        context,
        RouterNames.mini,
        queryParameters: {'wx_id': banner.wxId, 'wx_path': banner.wxPath},
      );
    } else if (banner.url.isNotEmpty) {
      AppRouter.pushNamed<void>(
        context,
        RouterNames.web,
        queryParameters: {'url': banner.url},
      );
    } 
  }

  @override
  void didUpdateWidget(covariant BannerWidget oldWidget) {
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
                onTap: () => _openBanner(banner),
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
