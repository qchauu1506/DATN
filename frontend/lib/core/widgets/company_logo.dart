import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo phủ kín khung, giữ nguyên tỉ lệ ảnh; radius = size / 2 cho hình tròn.
class CompanyLogo extends StatelessWidget {
  final String url;
  final double size;
  final double? radius;
  final BoxFit fit;

  const CompanyLogo({
    super.key,
    required this.url,
    this.size = 48,
    this.radius,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius ?? size * .25);
    final fallback = Center(
      child: Icon(Icons.apartment_rounded,
          color: AppColors.blue, size: size * .52),
    );

    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: corners,
        child: ColoredBox(
          color: Colors.white,
          child: url.trim().isEmpty
              ? ColoredBox(color: AppColors.lightBlue, child: fallback)
              : Image.network(
                  url,
                  width: size,
                  height: size,
                  fit: fit,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) =>
                      ColoredBox(color: AppColors.lightBlue, child: fallback),
                  frameBuilder: (context, child, frame, sync) =>
                      sync || frame != null
                          ? child
                          : ColoredBox(color: AppColors.lightBlue, child: fallback),
                ),
        ),
      ),
    );
  }
}
