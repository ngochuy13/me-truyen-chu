import 'package:flutter/material.dart';

import '../../services/source/source_registry.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';

/// Thẻ một nguồn: tên nguồn, số chương, và "+N" khi nhiều chương hơn bản đang
/// xem. Thẻ của nguồn đang xem tô nổi (kiểu hero) và không bấm được.
class SourceCard extends StatelessWidget {
  final String sourceId;
  final int chapters;
  final bool current;

  /// Chênh số chương so với bản đang xem (dương = nhiều hơn).
  final int extra;
  final VoidCallback? onTap;

  const SourceCard({
    super.key,
    required this.sourceId,
    required this.chapters,
    this.current = false,
    this.extra = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final label = SourceRegistry.find(sourceId)?.label ?? sourceId;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 128, maxWidth: 180),
      child: GlassCard(
        style: current ? GlassCardStyle.hero : GlassCardStyle.card,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  current ? Icons.check_circle_rounded : Icons.public_rounded,
                  size: 14,
                  color: current ? palette.accent : palette.textFaint,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    current
                        ? 'Đang xem'
                        : chapters > 0
                        ? '$chapters chương'
                        : 'Chưa rõ số chương',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (extra > 0) ...[
                  const SizedBox(width: 6),
                  _ExtraBadge(extra: extra),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtraBadge extends StatelessWidget {
  final int extra;
  const _ExtraBadge({required this.extra});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: 'Nhiều hơn $extra chương',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '+$extra',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: palette.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
