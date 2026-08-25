import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Banner nhẹ báo lỗi tải chi tiết — số liệu đang hiện có thể là bản cũ từ danh
/// sách. Có nút thử lại; ẩn khi người dùng đã thấy hoặc tải lại thành công.
class DetailErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const DetailErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: scheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppControl.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Không tải được chi tiết: $message',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          ),
        ),
      ),
    );
  }
}
