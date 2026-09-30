import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// Chọn thư mục lưu bằng hộp thoại của hệ điều hành. `null` khi người dùng huỷ;
/// ném lỗi khi nền tảng không mở được hộp thoại.
Future<String?> pickDownloadFolder(String current) async {
  // Chỉ gợi ý thư mục hiện tại khi nó có thật, kẻo hộp thoại lỗi vì path rác.
  final start = await Directory(current).exists() ? current : null;
  final picked = await FilePicker.getDirectoryPath(
    dialogTitle: 'Chọn thư mục lưu truyện',
    initialDirectory: start,
    lockParentWindow: true,
  );
  return picked == null || picked.isEmpty ? null : picked;
}

/// Mở thư mục lưu trong Finder (chỉ macOS có `open`; nơi khác chỉ tạo thư mục).
Future<void> openDownloadFolder(String path) async {
  await Directory(path).create(recursive: true);
  if (Platform.isMacOS) await Process.run('open', [path]);
}

/// Hộp thoại xác nhận xoá; `true` khi người dùng bấm "Xoá".
Future<bool> confirmDelete(
  BuildContext context,
  String title,
  String message,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Xoá'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
