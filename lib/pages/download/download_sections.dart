import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/epub_settings.dart';
import '../../services/epub/epub_download_service.dart';
import '../../widgets/status_views.dart';

/// Một truyện đã tải về máy (đọc từ thư mục epub).
class DownloadedBook {
  final String title;
  final String author;
  final String bookId;
  final String source;
  final String? coverUrl;
  final int done;
  final int total;
  final String path;
  final int sizeBytes;

  const DownloadedBook({
    required this.title,
    required this.author,
    required this.bookId,
    required this.source,
    required this.coverUrl,
    required this.done,
    required this.total,
    required this.path,
    required this.sizeBytes,
  });

  bool get complete => total > 0 && done >= total;
}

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
        _SectionTitle('Cài đặt'),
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
class DownloadingSection extends StatelessWidget {
  /// Huỷ một truyện theo [bookId] — do `download_page` cấp để section gọn.
  final ValueChanged<String> onCancel;

  const DownloadingSection({super.key, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final service = EpubDownloadService.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Đang tải'),
        ValueListenableBuilder<EpubJobStatus?>(
          valueListenable: service.status,
          builder: (context, s, _) {
            final active = s != null && s.phase != EpubPhase.done;
            return ValueListenableBuilder<List<EpubPendingJob>>(
              valueListenable: service.pending,
              builder: (context, queued, _) {
                if (!active && queued.isEmpty) {
                  return _Muted('Không có truyện nào đang tải.');
                }
                return Column(
                  children: [
                    if (active)
                      _ActiveCard(
                        status: s,
                        onCancel: () => onCancel(s.bookId),
                      ),
                    for (final t in queued)
                      _QueuedTile(job: t, onCancel: () => onCancel(t.bookId)),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _ActiveCard extends StatelessWidget {
  final EpubJobStatus status;
  final VoidCallback onCancel;
  const _ActiveCard({required this.status, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = status;
    final value = s.total == 0 ? null : s.done / s.total;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.title.isEmpty ? 'Truyện' : s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                // Huỷ truyện đang tải (không đụng các mục chờ phía sau).
                IconButton(
                  tooltip: 'Huỷ',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: onCancel,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (s.phase == EpubPhase.waitingWifi) ...[
                  Icon(
                    Icons.wifi_off,
                    size: 15,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(_label(s), style: theme.textTheme.bodySmall),
                ),
              ],
            ),
            // Chờ WiFi thì chưa có tiến độ để hiện.
            if (s.phase != EpubPhase.waitingWifi) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: value),
              const SizedBox(height: 6),
              Text(
                '${s.done}/${s.total} chương',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _label(EpubJobStatus s) => switch (s.phase) {
    EpubPhase.listing => 'Đang lấy danh sách chương…',
    EpubPhase.downloading => 'Đang tải chương…',
    EpubPhase.error => s.message ?? 'Có lỗi khi tải.',
    EpubPhase.done => 'Đã tải xong.',
    EpubPhase.waitingWifi => 'Đang chờ WiFi để tải…',
  };
}

class _QueuedTile extends StatelessWidget {
  final EpubPendingJob job;
  final VoidCallback onCancel;
  const _QueuedTile({required this.job, required this.onCancel});

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    leading: const Icon(Icons.schedule),
    title: Text(job.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: const Text('Chờ tải'),
    trailing: IconButton(
      tooltip: 'Huỷ',
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.close, size: 20),
      onPressed: onCancel,
    ),
  );
}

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
            Expanded(child: _SectionTitle('Đã tải (${books.length})')),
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
          if (!book.complete)
            TextButton(
              onPressed: () => _resume(context),
              child: const Text('Tải tiếp'),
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
    EpubDownloadService.instance.resume(
      bookId: book.bookId,
      title: book.title,
      author: book.author,
      coverUrl: book.coverUrl,
      source: book.source,
    );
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
        _SectionTitle('Dọn dẹp'),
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

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class _Muted extends StatelessWidget {
  final String text;
  const _Muted(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.outline,
      ),
    );
  }
}
