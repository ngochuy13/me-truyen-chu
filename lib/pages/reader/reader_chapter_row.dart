import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../theme/reader/reader_theme.dart';

/// Một hàng trong mục lục của trình đọc: ô số chương + tên + nhãn trạng thái.
class ReaderChapterRow extends StatelessWidget {
  final ChapterNavItem item;
  final ReaderTheme theme;
  final bool isCurrent;
  final VoidCallback onTap;

  const ReaderChapterRow({
    super.key,
    required this.item,
    required this.theme,
    required this.isCurrent,
    required this.onTap,
  });

  /// "Chương N" ở trên, tên chương ở dưới. Nếu tên đã tự mang chữ "Chương"
  /// (vài nguồn nhét sẵn số vào tên) thì dùng luôn tên cho khỏi lặp.
  Widget _title(Color onBg) {
    final name = item.name.trim();
    final nameLeadsWithLabel = name.toLowerCase().startsWith('chương');
    final primary = name.isNotEmpty && nameLeadsWithLabel
        ? name
        : 'Chương ${item.number}';
    final secondary = name.isEmpty || nameLeadsWithLabel ? null : name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          primary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            color: onBg.withValues(alpha: isCurrent ? 1 : 0.9),
          ),
        ),
        if (secondary != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              secondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: onBg.withValues(alpha: isCurrent ? 0.7 : 0.55),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: isCurrent ? onBg.withValues(alpha: 0.08) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: onBg.withValues(alpha: isCurrent ? 0.16 : 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${item.number}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: onBg.withValues(alpha: isCurrent ? 1 : 0.8),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: _title(onBg)),
            if (isCurrent)
              Text(
                'Đang đọc',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: onBg.withValues(alpha: 0.55),
                ),
              )
            else if (item.isLocked)
              Icon(
                Icons.lock_outline,
                size: 18,
                color: onBg.withValues(alpha: 0.4),
              ),
          ],
        ),
      ),
    );
  }
}
