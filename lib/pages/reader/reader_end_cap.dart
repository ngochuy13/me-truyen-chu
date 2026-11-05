import 'package:flutter/material.dart';

/// "Điểm dừng cuối chương": dòng khép + nút chương sau ngay trong nội dung —
/// đọc tới đáy là thấy lối ra, khỏi phải với xuống nav bar.
class ReaderEndCap extends StatelessWidget {
  final VoidCallback? onOpenNext;
  final Color textColor;
  final int chapterNumber;

  const ReaderEndCap({
    super.key,
    required this.onOpenNext,
    required this.textColor,
    required this.chapterNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Center(
          child: Text(
            onOpenNext == null
                ? '— Hết truyện —'
                : '— Hết chương $chapterNumber —',
            style: TextStyle(
              fontSize: 14,
              color: textColor.withValues(alpha: 0.5),
            ),
          ),
        ),
        if (onOpenNext != null)
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 28),
            child: FilledButton.icon(
              onPressed: onOpenNext,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Chương sau'),
            ),
          ),
      ],
    );
  }
}
