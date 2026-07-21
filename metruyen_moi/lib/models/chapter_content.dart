/// Nội dung một chương sau khi đã giải mã.
///
/// Backend mới KHÔNG trả `next`/`previous` trong chi tiết chương — điều hướng
/// chương trước/sau được suy ra từ `/chapter/select-list` phía trình đọc.
class ChapterContent {
  final String id;
  final String bookId;
  final String name;
  final int index; // `number`
  final List<String> paragraphs;
  final bool isLocked;

  const ChapterContent({
    required this.id,
    required this.bookId,
    required this.name,
    required this.index,
    required this.paragraphs,
    required this.isLocked,
  });

  bool get isEmpty => paragraphs.isEmpty;
}
