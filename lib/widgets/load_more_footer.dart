import 'package:flutter/material.dart';

/// Footer cho danh sách phân trang — không im lặng khi tải thêm:
/// spinner khi đang tải, nút thử lại khi load-more thất bại, và khoảng trống
/// nhỏ khi xong. Dùng chung cho các màn danh sách (Đang đọc, Tìm kiếm...).
class LoadMoreFooter extends StatelessWidget {
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  const LoadMoreFooter({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tải thêm thất bại — thử lại'),
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}
