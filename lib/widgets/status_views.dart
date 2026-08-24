import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Trạng thái rỗng (guide §8.7): icon + tiêu đề + mô tả + **một lối ra**.
///
/// Hai kiểu: *chưa có gì* → kèm [action] để tạo cái đầu tiên; *không khớp bộ
/// lọc* → dùng [EmptyView.noMatches], sửa bằng cách đổi bộ lọc chứ không cần
/// nút. Mỗi trạng thái rỗng phải nói được **làm gì tiếp**.
class EmptyView extends StatelessWidget {
  final String message;

  /// Câu phụ nói rõ bước kế tiếp.
  final String? hint;
  final IconData icon;
  final Widget? action;

  /// Bản gọn cho vùng hẹp (trong card, cột phụ).
  final bool compact;

  const EmptyView({
    super.key,
    required this.message,
    this.hint,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.compact = false,
  });

  /// Có dữ liệu nhưng bộ lọc không khớp — không có action, đổi bộ lọc là xong.
  const EmptyView.noMatches({super.key, this.hint})
    : message = 'Không có truyện nào khớp bộ lọc.',
      icon = Icons.filter_alt_off_outlined,
      action = null,
      compact = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 32 : 44, color: palette.textFaint),
            SizedBox(height: compact ? AppSpace.normal : AppSpace.loose),
            Text(
              message,
              textAlign: TextAlign.center,
              style: compact
                  ? theme.textTheme.bodyMedium
                  : theme.textTheme.titleSmall,
            ),
            if (hint != null) ...[
              const SizedBox(height: AppSpace.tight + 2),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.textFaint,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.loose),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Lỗi kèm lối ra: câu người-đọc-hiểu + nút thử lại.
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.cloud_off_outlined,
      message: message,
      action: OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded, size: AppControl.iconSize),
        label: const Text('Thử lại'),
      ),
    );
  }
}
