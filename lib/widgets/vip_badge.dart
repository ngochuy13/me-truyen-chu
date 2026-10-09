import 'package:flutter/material.dart';

/// Nhãn "VIP" nhỏ gắn trên thẻ truyện và trang chi tiết cho nguồn đánh dấu
/// truyện VIP (hiện là truyendocviet — xem `Story.showVip`).
class VipBadge extends StatelessWidget {
  /// Nền mờ để đọc được khi nằm đè lên ảnh bìa (thẻ dạng lưới, header chi tiết).
  final bool onCover;

  const VipBadge({super.key, this.onCover = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = onCover ? Colors.white : Colors.amber.shade800;
    return Semantics(
      label: 'Truyện VIP',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: onCover
              ? Colors.black.withValues(alpha: 0.45)
              : Colors.amber.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(6),
          border: onCover
              ? null
              : Border.all(color: Colors.amber.shade600.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium_rounded, size: 12, color: fg),
            const SizedBox(width: 2),
            Text(
              'VIP',
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
