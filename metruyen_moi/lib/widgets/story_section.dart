import 'package:flutter/material.dart';

import '../models/story.dart';

/// Tiêu đề một mục ở màn hình chính: title + link "Xem thêm" (tùy chọn).
class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const SectionHeader({super.key, required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const Spacer(),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('Xem thêm')),
        ],
      ),
    );
  }
}

/// Mục truyện cuộn ngang (vd "Mới nhất", "Đề cử") — thẻ bìa gọn + tên.
class StorySection extends StatelessWidget {
  final String title;
  final List<Story> stories;
  final ValueChanged<Story> onTap;
  final VoidCallback? onSeeAll;
  const StorySection({
    super.key,
    required this.title,
    required this.stories,
    required this.onTap,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    if (stories.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title, onSeeAll: onSeeAll),
        SizedBox(
          height: 214,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: stories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: 118,
              child: _StripCard(
                story: stories[i],
                onTap: () => onTap(stories[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thẻ gọn cho dải cuộn ngang: bìa 3:4 + tối đa 2 dòng tên.
class _StripCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  const _StripCard({required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final url = story.poster.cover ?? story.poster.list;
    final placeholder =
        Icon(Icons.menu_book_rounded, color: scheme.outline, size: 28);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  border: Border.all(color: scheme.outlineVariant),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: (url != null && url.isNotEmpty)
                    ? Image.network(url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(child: placeholder))
                    : Center(child: placeholder),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            story.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(height: 1.2),
          ),
        ],
      ),
    );
  }
}
