import 'package:flutter/material.dart';

import '../utils/image_cache.dart';

/// Ảnh bìa truyện với bo góc, đổ bóng nhẹ, placeholder và xử lý lỗi ảnh.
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
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHighest, scheme.surfaceContainerHigh],
        ),
      ),
      child: Icon(Icons.menu_book_rounded, color: scheme.outline, size: 24),
    );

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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: (url == null || url!.isEmpty)
            ? placeholder
            : Image.network(
                url!,
                width: width,
                height: height,
                fit: BoxFit.cover,
                // Giải mã đúng cỡ hiển thị -> đỡ tốn RAM/decode khi cuộn.
                cacheWidth: decodeWidth(context, width),
                errorBuilder: (_, _, _) => placeholder,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }
}
