import 'story.dart';

/// Một mục trong danh sách "Đang đọc": bộ truyện + tiến độ đọc.
///
/// Model thuần dữ liệu — mỗi nguồn tự dịch qua `SourceMapper.reading`.
class Reading {
  final String bookId;
  final String chapterId; // chương đang đọc dở (để mở đọc tiếp)
  final int chapterIndex;
  final DateTime? updatedAt;
  final Story book;

  /// Nguồn truyện mà bản ghi thuộc về (khoá `NovelSource.id`). Rỗng với mục
  /// đọc từ máy chủ chưa gắn nguồn — lớp facade điền khi lưu/trộn cục bộ.
  final String source;

  const Reading({
    required this.bookId,
    required this.chapterId,
    required this.chapterIndex,
    required this.updatedAt,
    required this.book,
    this.source = '',
  });

  /// Số chương còn lại chưa đọc (nếu biết tổng số chương).
  int get remaining {
    final total = book.latestIndex;
    if (total <= 0) return 0;
    return (total - chapterIndex).clamp(0, total);
  }
}
