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

  /// Truyện đã bị giấu khỏi danh sách "Đang đọc" hay chưa.
  ///
  /// Giấu chứ không xoá: tiến độ đọc vẫn còn nguyên, mở lại truyện là đọc tiếp
  /// đúng chỗ cũ. "Đang đọc" là lịch sử — xoá một mục vì lỡ đọc thử một chương
  /// là mất thật, còn giấu thì luôn lấy lại được.
  final bool hidden;

  /// Truyện đã bị **xoá** khỏi danh sách "Đang đọc" hay chưa.
  ///
  /// Mạnh hơn [hidden]: mục đã xoá biến khỏi cả nhóm "Đang ẩn". Bản ghi vẫn
  /// nằm lại trong kho làm *bia mộ* — xoá trắng thì vòng đồng bộ kế tiếp kéo
  /// truyện đó từ máy chủ về lại, người dùng xoá mười lần vẫn thấy nó mọc lên.
  /// Đọc lại truyện là bia mộ tự mất (xem `LocalReadingsStore.record`).
  final bool deleted;

  /// Lần cuối trạng thái tủ ([hidden] / [deleted]) đổi (millis). Là dấu để
  /// trộn giữa các máy: bên ra tay sau thắng. Ghi cả lượt *hiện lại* chứ không
  /// chỉ lượt giấu, nếu không máy kia sẽ giấu lại ở vòng đồng bộ sau.
  final int hiddenAt;

  const Reading({
    required this.bookId,
    required this.chapterId,
    required this.chapterIndex,
    required this.updatedAt,
    required this.book,
    this.source = '',
    this.seenLatest = 0,
    this.hidden = false,
    this.deleted = false,
    this.hiddenAt = 0,
  });

  /// [book] đã gắn lại nguồn gốc. Bản ghi giữ id nguồn tách rời truyện — thẻ
  /// danh sách cần nó để ghi tên nguồn, trang chi tiết cần để mở đúng nguồn.
  Story get story => book.withOrigin(source);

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
