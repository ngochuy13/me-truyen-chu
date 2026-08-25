import 'package:flutter/material.dart';

import 'section_shared.dart';

/// Khối dọn dẹp: giải phóng RAM (cache ảnh) + dung lượng (truyện đã tải).
class CleanupSection extends StatelessWidget {
  final VoidCallback onClearImageCache;
  final VoidCallback? onDeleteAll; // null = không có truyện để xoá

  const CleanupSection({
    super.key,
    required this.onClearImageCache,
    this.onDeleteAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Dọn dẹp'),
        OutlinedButton.icon(
          onPressed: onClearImageCache,
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('Xoá cache ảnh'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onDeleteAll,
          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
          label: const Text('Xoá tất cả truyện đã tải'),
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Xoá cache ảnh giải phóng RAM khi app phình vì lướt nhiều bìa; '
          'xoá truyện giải phóng dung lượng máy.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}
