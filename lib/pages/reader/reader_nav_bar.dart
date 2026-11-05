import 'package:flutter/material.dart';

import '../../theme/reader/reader_theme.dart';

/// Thanh điều hướng dưới của trình đọc: Trước / Mục lục / Sau.
class ReaderNavBar extends StatelessWidget {
  final ReaderTheme theme;

  /// `null` = không có chương trước/sau -> nút mờ.
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onOpenChapterList;

  const ReaderNavBar({
    super.key,
    required this.theme,
    required this.onPrev,
    required this.onNext,
    required this.onOpenChapterList,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.bg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: theme.text),
                  onPressed: onPrev,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Trước'),
                ),
              ),
              const SizedBox(width: 12),
              // Nút chỉ có icon — cần tooltip để screen reader đọc được tên
              // (tooltip đồng thời là nhãn semantic của nút).
              SizedBox(
                width: 52,
                height: 44,
                child: Tooltip(
                  message: 'Mục lục',
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.text,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: onOpenChapterList,
                    child: const Icon(Icons.format_list_bulleted),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Sau'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
