import 'story.dart';

/// Một mục trong danh sách "Đang đọc": bộ truyện + tiến độ đọc.
class Reading {
  final int bookId;
  final int chapterIndex; // chương đang đọc dở
  final DateTime? updatedAt;
  final Story book;

  const Reading({
    required this.bookId,
    required this.chapterIndex,
    required this.updatedAt,
    required this.book,
  });

  factory Reading.fromJson(Map<String, dynamic> json) {
    return Reading(
      bookId: (json['book_id'] as num).toInt(),
      chapterIndex: (json['chapter_index'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      book: Story.fromJson(json['book'] as Map<String, dynamic>),
    );
  }

  /// Số chương còn lại chưa đọc (nếu biết tổng số chương).
  int get remaining {
    final total = book.latestIndex;
    if (total <= 0) return 0;
    return (total - chapterIndex).clamp(0, total);
  }
}
