import 'dart:io';

import 'package:flutter/material.dart';

import '../../../services/epub/epub_download_service.dart';
import '../../../services/epub/epub_library.dart';
import '../../../widgets/status_views.dart';
import 'section_shared.dart';

/// Khối truyện đã tải xong về máy.
class DownloadedSection extends StatelessWidget {
  final List<DownloadedBook> books;
  final bool loading;
  final VoidCallback onOpenFolder;
  final ValueChanged<DownloadedBook> onOpen;
  final ValueChanged<DownloadedBook> onDelete;

  const DownloadedSection({
    super.key,
    required this.books,
    required this.loading,
    required this.onOpenFolder,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle('Đã tải (${books.length})')),
            // `open` chỉ có trên macOS; iOS xem file qua app Files.
            if (Platform.isMacOS)
              TextButton.icon(
                onPressed: onOpenFolder,
                icon: const Icon(Icons.folder_open, size: 18),
                label: const Text('Mở thư mục'),
              ),
          ],
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (books.isEmpty)
          const EmptyView(
            compact: true,
            icon: Icons.download_for_offline_outlined,
            message: 'Chưa có truyện nào được tải về.',
            hint: 'Mở một truyện và bật "Tự tải EPUB" trong cài đặt tải xuống.',
          )
        else
          for (final b in books)
            _DownloadedTile(
              book: b,
              onOpen: () => onOpen(b),
              onDelete: () => onDelete(b),
            ),
      ],
    );
  }
}

class _DownloadedTile extends StatelessWidget {
  final DownloadedBook book;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  const _DownloadedTile({
    required this.book,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onOpen,
      leading: Icon(
        book.complete ? Icons.check_circle : Icons.menu_book_outlined,
        color: book.complete ? Colors.green : theme.colorScheme.outline,
      ),
      title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${book.done}/${book.total} chương · ${_size(book.sizeBytes)}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Kẹt chương khoá thì tải tiếp cũng chẳng thêm được gì.
          if (book.hasPending)
            TextButton(
              onPressed: () => _resume(context),
              child: const Text('Tải tiếp'),
            ),
          IconButton(
            tooltip: 'Đọc ngay',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.auto_stories_outlined,
              color: theme.colorScheme.primary,
            ),
            onPressed: onOpen,
          ),
          IconButton(
            tooltip: 'Xoá',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline, color: theme.colorScheme.outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }

  void _resume(BuildContext context) {
    EpubDownloadService.instance.resume(book);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đang tải tiếp…')));
  }

  String _size(int bytes) {
    if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
    if (bytes >= 1 << 10) return '${(bytes / (1 << 10)).toStringAsFixed(0)} KB';
    return '$bytes B';
  }
}

/// Khối dọn dẹp: giải phóng RAM (cache ảnh) + dung lượng (truyện đã tải).
