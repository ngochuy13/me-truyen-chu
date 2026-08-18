import 'package:flutter/material.dart';

import 'app_cover.dart';

/// Ảnh bìa truyện với bo góc, đổ bóng nhẹ, placeholder và **disk cache**
/// (dùng [AppCover]).
class StoryCover extends StatelessWidget {
  final String? url;
  final double width;
  final double height;
  final double radius;

  const StoryCover({
    super.key,
    required this.url,
    this.width = 66,
    this.height = 92,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: AppCover(
        url: url,
        width: width,
        height: height,
        radius: radius,
      ),
    );
  }
}
