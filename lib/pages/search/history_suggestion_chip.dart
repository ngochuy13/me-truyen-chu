import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Pill một từ khoá trong lịch sử tìm — biểu tượng lịch sử + bấm để chạy lại
/// tìm kiếm. Riêng widget này (không tái dùng [ActiveFilterChip] ở home vốn
/// mang icon "xoá") để không gây hiểu lầm là xoá mục lịch sử.
class HistorySuggestionChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const HistorySuggestionChip({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(AppControl.pillRadius);
    return Material(
      color: palette.cardBg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history_rounded, size: 13, color: palette.textFaint),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppControl.pillFontSize - 1,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
