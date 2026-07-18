import 'package:flutter/material.dart';

import '../models/story.dart';
import '../utils/formatters.dart';
import 'story_cover.dart';

/// Thẻ hiển thị một truyện trong danh sách.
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
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoryCover(url: story.poster.list, width: 66, height: 92),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      story.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                    const SizedBox(height: 8),
                    if (story.reviewScore > 0) _RatingRow(score: story.reviewScore),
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
      ),
    );
  }
}

class _RatingRow extends StatelessWidget {
  final double score;
  const _RatingRow({required this.score});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final full = score.floor();
    final half = (score - full) >= 0.5;
    return Row(
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            i < full
                ? Icons.star_rounded
                : (i == full && half
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded),
            size: 15,
            color: Colors.amber.shade600,
          ),
        const SizedBox(width: 5),
        Text(score.toStringAsFixed(1),
            style: theme.textTheme.labelSmall
                ?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  final Story story;
  const _MetaRow({required this.story});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.labelSmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Meta(icon: Icons.menu_book_rounded, text: 'C.${story.latestIndex}', style: muted),
        if (story.viewCount > 0)
          _Meta(
              icon: Icons.visibility_rounded,
              text: compactNumber(story.viewCount),
              style: muted),
        if (story.statusName.isNotEmpty) _StatusPill(text: story.statusName),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final TextStyle? style;
  const _Meta({required this.icon, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: style?.color),
        const SizedBox(width: 4),
        Text(text, style: style),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  const _StatusPill({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = text.contains('Full') || text.contains('Hoàn');
    final bg = done
        ? Colors.green.withValues(alpha: 0.15)
        : theme.colorScheme.primaryContainer;
    final fg = done ? Colors.green.shade700 : theme.colorScheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: theme.textTheme.labelSmall
              ?.copyWith(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}
