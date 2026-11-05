import 'package:flutter/material.dart';

import '../../theme/reader/reader_theme.dart';

/// Việc người dùng chọn làm với một đoạn văn vừa nhấn giữ.
enum ParagraphAction { bookmark, filter, copy }

/// Menu khi nhấn giữ một đoạn văn: đánh dấu, lọc bỏ, sao chép.
Future<ParagraphAction?> showParagraphMenu(
  BuildContext context, {
  required String paragraph,
  required ReaderTheme theme,
}) {
  final onBg = theme.text;
  return showModalBottomSheet<ParagraphAction>(
    context: context,
    showDragHandle: true,
    backgroundColor: theme.bg,
    builder: (sheet) {
      Widget item(ParagraphAction action, IconData icon, String label) =>
          ListTile(
            leading: Icon(icon, color: onBg),
            title: Text(label, style: TextStyle(color: onBg)),
            onTap: () => Navigator.of(sheet).pop(action),
          );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                paragraph.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: onBg.withValues(alpha: 0.6)),
              ),
            ),
            item(
              ParagraphAction.bookmark,
              Icons.bookmark_add_outlined,
              'Đánh dấu đoạn này',
            ),
            item(
              ParagraphAction.filter,
              Icons.filter_alt_outlined,
              'Lọc bỏ đoạn / cụm chữ này',
            ),
            item(ParagraphAction.copy, Icons.copy_rounded, 'Sao chép'),
          ],
        ),
      );
    },
  );
}
