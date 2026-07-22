import 'story.dart';

/// Một mục trong danh sách "Đang đọc": bộ truyện + tiến độ đọc.
///
/// Nguồn: `/v2/users/me/reading-history` (cần đăng nhập) — mỗi mục là một bản
/// ghi `reading-state` kèm `book` (rút gọn) và `currentChapterData`. Backend
/// dùng camelCase + id chuỗi; parse khoan dung với vài biến thể tên khoá.
class Reading {
  final String bookId;
  final String chapterId; // chương đang đọc dở (để mở đọc tiếp)
  final int chapterIndex;
  final DateTime? updatedAt;
  final Story book;

  const Reading({
    required this.bookId,
    required this.chapterId,
    required this.chapterIndex,
    required this.updatedAt,
    required this.book,
  });

  factory Reading.fromJson(Map<String, dynamic> json) {
    final book = json['book'];
    final chapter = json['currentChapterData'] ?? json['chapter'];
    return Reading(
      bookId: (json['bookId'] ?? (book is Map ? book['_id'] : null))
              ?.toString() ??
          '',
      chapterId: (json['chapterId'] ?? (chapter is Map ? chapter['_id'] : null))
              ?.toString() ??
          '',
      chapterIndex: (json['currentChapter'] ??
              json['chapterNumber'] ??
              json['number'] ??
              (chapter is Map ? chapter['number'] : null) ??
              0) as int,
      updatedAt: DateTime.tryParse(
          (json['lastReadAt'] ?? json['updatedAt'] ?? '').toString()),
      book: book is Map<String, dynamic>
          ? Story.fromJson(book)
          : const Story(
              id: '',
              name: '',
              slug: '',
              synopsis: '',
              author: '',
              statusName: '',
              latestIndex: 0,
              poster: Poster(),
            ),
    );
  }

  /// Mục "đang đọc" từ backend lonoapp/metruyencv (`/readings`).
  factory Reading.fromLono(Map<String, dynamic> json) {
    return Reading(
      bookId: (json['book_id'] ?? '').toString(),
      chapterId: (json['chapter_id'] ?? '').toString(),
      chapterIndex: (json['chapter_index'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      book: json['book'] is Map<String, dynamic>
          ? Story.fromLono(json['book'])
          : const Story(
              id: '',
              name: '',
              slug: '',
              synopsis: '',
              author: '',
              statusName: '',
              latestIndex: 0,
              poster: Poster(),
            ),
    );
  }

  /// Số chương còn lại chưa đọc (nếu biết tổng số chương).
  int get remaining {
    final total = book.latestIndex;
    if (total <= 0) return 0;
    return (total - chapterIndex).clamp(0, total);
  }
}
