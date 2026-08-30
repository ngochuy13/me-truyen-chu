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

  /// Tổng số chương **lúc người dùng đọc lần gần nhất** — cái mốc để biết sau
  /// đó nguồn ra thêm bao nhiêu chương.
  ///
  /// `0` nghĩa là chưa có mốc: nguồn không cho tổng số chương ở thời điểm đó.
  /// Không mốc thì không bao giờ báo "chương mới" — trừ đi con số không có chỉ
  /// đẻ ra một huy hiệu vô nghĩa kiểu "còn 250 chương mới" cho truyện đọc dở
  /// từ đời nào.
  final int seenLatest;

  const Reading({
    required this.bookId,
    required this.chapterId,
    required this.chapterIndex,
    required this.updatedAt,
    required this.book,
    this.source = '',
    this.seenLatest = 0,
  });

  /// Số chương nguồn ra thêm **kể từ lần đọc gần nhất** — con số trên huy hiệu
  /// "N chương mới". Khác [remaining] (chưa đọc tới) ở chỗ nó chỉ đếm phần vừa
  /// xuất hiện: đọc dở giữa truyện dài vẫn không báo gì cho tới khi có chương
  /// thật sự mới.
  int get freshChapters {
    if (seenLatest <= 0) return 0;
    final total = book.latestIndex;
    return total <= seenLatest ? 0 : total - seenLatest;
  }

  /// Số chương còn lại chưa đọc (nếu biết tổng số chương).
  int get remaining {
    final total = book.latestIndex;
    if (total <= 0) return 0;
    return (total - chapterIndex).clamp(0, total);
  }
}
