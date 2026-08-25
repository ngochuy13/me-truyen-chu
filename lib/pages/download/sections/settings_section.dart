import 'dart:io';

import 'package:flutter/material.dart';

import '../../../models/epub_settings.dart';
import 'section_shared.dart';

/// Khối cấu hình: bật/tắt tự tải + thư mục lưu.
class DownloadSettingsSection extends StatelessWidget {
  final EpubSettings settings;
  final TextEditingController pathController;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<String> onPathSubmitted;
  final VoidCallback onResetPath;
  final VoidCallback onPickPath;

  const DownloadSettingsSection({
    super.key,
    required this.settings,
    required this.pathController,
    required this.onEnabledChanged,
    required this.onPathSubmitted,
    required this.onResetPath,
    required this.onPickPath,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // iOS: thư mục do app quản lý (sandbox) -> chỉ đọc. Nền tảng khác cho sửa.
    final editable = !Platform.isIOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Cài đặt'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: settings.enabled,
          onChanged: onEnabledChanged,
          title: const Text('Tự tải chương khi đọc'),
          subtitle: const Text(
            'Chỉ tải khi có WiFi (không WiFi thì xếp hàng, có lại tự tải tiếp). '
            'Mỗi lượt 10 chương; chương đã tải đọc được cả khi offline.',
          ),
        ),
        const SizedBox(height: 8),
        Text('Thư mục lưu', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: pathController,
          enabled: editable,
          onSubmitted: onPathSubmitted,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            isDense: true,
            hintText: EpubSettings.defaultPath,
            suffixIcon: editable
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Chọn thư mục',
                        icon: const Icon(Icons.folder_open),
                        onPressed: onPickPath,
                      ),
                      IconButton(
                        tooltip: 'Về mặc định',
                        icon: const Icon(Icons.restart_alt),
                        onPressed: onResetPath,
                      ),
                    ],
                  )
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          editable
              ? 'Bấm biểu tượng thư mục để chọn, hoặc gõ đường dẫn rồi nhấn Enter. '
                    'Thư mục sẽ được tạo nếu chưa có.'
              : 'Thư mục do app quản lý. Xem file trong app Files → Metruyen Moi → books.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}

/// Khối truyện đang tải / chờ tải — lắng nghe trực tiếp service.
