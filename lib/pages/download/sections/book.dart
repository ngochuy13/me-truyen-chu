/// Một truyện đã tải về máy (đọc từ thư mục epub).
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
