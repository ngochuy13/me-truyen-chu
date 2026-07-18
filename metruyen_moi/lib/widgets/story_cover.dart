import 'package:flutter/material.dart';

/// Ảnh bìa truyện với bo góc, placeholder và xử lý lỗi ảnh.
class StoryCover extends StatelessWidget {
  final String? url;
  final double width;
  final double height;

  const StoryCover({
    super.key,
    required this.url,
    this.width = 56,
    this.height = 78,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(Icons.menu_book_outlined,
          color: Theme.of(context).colorScheme.outline),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: (url == null || url!.isEmpty)
          ? placeholder
          : Image.network(
              url!,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
  }
}
