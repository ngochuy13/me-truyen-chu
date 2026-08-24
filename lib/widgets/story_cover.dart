import 'package:flutter/material.dart';

import 'app_cover.dart';

/// Ảnh bìa truyện với bo góc, đổ bóng nhẹ, placeholder và **disk cache**
/// (dùng [AppCover]).
///
/// Đổ bóng là tuỳ chọn: mặc định bật cho nơi dùng standalone (header chi tiết,
/// reader...). Nơi nào đã nằm trong card có bóng riêng (vd thẻ danh sách dùng
/// [GlassCard]) thì tắt để khỏi đổ chồng hai lớp bóng mỗi bìa — đỡ giật khi
/// cuộn danh sách dài.
class StoryCover extends StatelessWidget {
  final String? url;
  final double width;
  final double height;
  final double radius;

  /// Đổ bóng riêng cho bìa. Bật khi bìa đứng độc lập; tắt khi đã có card bao.
  final bool shadow;

  const StoryCover({
    super.key,
    required this.url,
    this.width = 66,
    this.height = 92,
    this.radius = 10,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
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
