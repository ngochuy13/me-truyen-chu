import 'package:flutter/material.dart';

import 'section_shared.dart';

/// Khối "Sao lưu & Đồng bộ": xuất dữ liệu đọc ra một file JSON rồi nhập lại ở
/// máy khác. Không cần máy chủ — file tự bưng qua Zalo/Drive/USB.
class BackupSection extends StatelessWidget {
  final VoidCallback onExport;
  final VoidCallback onImport;

  /// Đang xuất hoặc đang nhập -> khoá cả hai nút cho khỏi bấm chồng.
  final bool busy;

  const BackupSection({
    super.key,
    required this.onExport,
    required this.onImport,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Sao lưu & Đồng bộ'),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onExport,
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: const Text('Xuất file'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onImport,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Nhập file'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Xuất tủ "Đang đọc", chỗ đọc dở từng chương và cài đặt ra một file '
          'JSON; chép file sang máy khác rồi Nhập là có lại. Nhập là trộn — '
          'mỗi truyện giữ chương đọc xa nhất, không đè mất tiến độ. '
          'File không chứa mật khẩu hay phiên đăng nhập.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}

/// Hỏi trước khi nhập: có lấy luôn cài đặt (cỡ chữ, nền, bộ lọc, nguồn) của máy
/// kia không. Trả `null` nếu người dùng huỷ.
///
/// Tách riêng vì đây là phần **đè** dữ liệu duy nhất của luồng nhập — tủ truyện
/// và tiến độ chỉ trộn nên không cần hỏi.
Future<bool?> askRestoreSettings(BuildContext context) {
  var restore = false;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: const Text('Nhập dữ liệu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tủ truyện và chỗ đọc dở sẽ được trộn vào máy này — '
              'không mất gì đang có.',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: restore,
              onChanged: (v) => setState(() => restore = v ?? false),
              title: const Text('Lấy cả cài đặt'),
              subtitle: const Text(
                'Cỡ chữ, nền, font, bộ lọc, nguồn đang chọn — sẽ đè lên cài '
                'đặt của máy này.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, restore),
            child: const Text('Nhập'),
          ),
        ],
      ),
    ),
  );
}
