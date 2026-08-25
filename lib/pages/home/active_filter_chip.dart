import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Chip một bộ lọc đang active — bấm để xoá đúng chiều đó. Nền accent
/// wash + chữ accent: đọc là biết "đây là điều đang giới hạn danh sách".
class ActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const ActiveFilterChip({
    super.key,
    required this.label,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(AppControl.pillRadius);
    return Material(
      color: palette.accentWash,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onClear,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: AppControl.pillFontSize - 1,
                  fontWeight: FontWeight.w600,
                  color: palette.accentOnSurface,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.close_rounded,
                size: 13,
                color: palette.accentOnSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
