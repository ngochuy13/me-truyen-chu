import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../utils/image_cache.dart';

/// Placeholder bìa — dùng chung cho mọi [AppCover]: nền gradient phẳng (tông
/// theme Grid) + icon sách. Giữ đồng bộ thẩm mỹ khi ảnh chưa về hoặc tải lỗi.
class CoverPlaceholder extends StatelessWidget {
  final ColorScheme scheme;
  final double? width;
  final double? height;
  final double iconSize;

  const CoverPlaceholder({
    super.key,
    required this.scheme,
    this.width,
    this.height,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHighest, scheme.surfaceContainerHigh],
        ),
      ),
      child: Icon(Icons.menu_book_rounded, color: scheme.outline, size: iconSize),
    );
  }
}

/// Ảnh bìa truyện có **disk + memory cache** (qua `cached_network_image`) nên
/// mở lại app không phải tải lại ảnh từ mạng.
///
/// Thay cho `Image.network` rải rác trước đây. Vẫn decode đúng cỡ hiển thị
/// ([decodeWidth]) để không tốn RAM/thời gian decode khi cuộn danh sách.
class AppCover extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final double placeholderIconSize;

  /// `null`/rỗng -> hiện placeholder luôn, không cố tải mạng.
  final bool enabled;

  const AppCover({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.placeholderIconSize = 24,
    this.enabled = true,
  });

  bool get _usable => enabled && url != null && url!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = CoverPlaceholder(
      scheme: scheme,
      width: width,
      height: height,
      iconSize: placeholderIconSize,
    );
    if (!_usable) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: CachedNetworkImage(
          imageUrl: url!,
          width: width,
          height: height,
          fit: fit,
          // Decode đúng cỡ hiển thị (giữ nguyên tinh thần cacheWidth cũ).
          memCacheWidth: decodeWidth(context, width ?? 200),
          maxWidthDiskCache: decodeWidth(context, width ?? 200),
          placeholder: (_, _) => placeholder,
          errorWidget: (_, _, _) => placeholder,
          fadeInDuration: const Duration(milliseconds: 200),
          fadeInCurve: Curves.easeOut,
        ),
      ),
    );
  }
}
