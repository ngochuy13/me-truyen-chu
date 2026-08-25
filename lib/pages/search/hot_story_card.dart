import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../widgets/app_cover.dart';

/// Thẻ bìa nhỏ cho dải "Đọc nhiều" — cỡ cố định để dải luôn cao đều,
/// không phụ thuộc tên truyện dài ngắn.
class HotStoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  const HotStoryCard({super.key, required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = story.poster.cover ?? story.poster.list;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 118,
              height: 157,
              child: AppCover(
                url: url,
                fit: BoxFit.cover,
                placeholderIconSize: 28,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            story.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
