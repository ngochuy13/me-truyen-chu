import 'package:flutter/material.dart';

import '../models/story.dart';
import '../utils/formatters.dart';
import 'story_cover.dart';

/// Dòng hiển thị một truyện trong danh sách.
///
/// [trailing] cho phép màn hình gọi tuỳ biến phần bên phải (vd: tiến độ đọc).
class StoryListTile extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  final Widget? trailing;

  const StoryListTile({
    super.key,
    required this.story,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StoryCover(url: story.poster.list),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    story.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline),
                  ),
                  const SizedBox(height: 6),
                  _MetaRow(story: story),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final Story story;
  const _MetaRow({required this.story});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chip = theme.textTheme.labelSmall
        ?.copyWith(color: theme.colorScheme.primary);
    return Wrap(
      spacing: 12,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _icon(Icons.menu_book_outlined,
            'Chương ${story.latestIndex}', chip),
        if (story.viewCount > 0)
          _icon(Icons.remove_red_eye_outlined,
              compactNumber(story.viewCount), chip),
        if (story.statusName.isNotEmpty)
          Text(story.statusName, style: chip),
      ],
    );
  }

  Widget _icon(IconData icon, String text, TextStyle? style) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: style?.color),
        const SizedBox(width: 3),
        Text(text, style: style),
      ],
    );
  }
}
