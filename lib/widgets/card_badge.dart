import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Huy hiệu nhỏ (icon + chữ) gắn trên thẻ truyện — khung chung của
/// `SourceCountBadge` và `SourceTag` để hai cái luôn cùng một dáng.
class CardBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  /// Nhãn đọc cho trình đọc màn hình.
  final String semanticsLabel;

  /// Nền mờ để đọc được khi nằm đè lên ảnh bìa (thẻ dạng lưới).
  final bool onCover;

  const CardBadge({
    super.key,
    required this.icon,
    required this.text,
    required this.semanticsLabel,
    this.onCover = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = onCover ? Colors.white : context.palette.textSecondary;
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: onCover
              ? Colors.black.withValues(alpha: 0.45)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 3),
            // Tên nguồn dài ("Hoàng hôn trang sách") trong cột chữ hẹp: cắt
            // đuôi chứ không tràn vạch vàng-đen.
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
