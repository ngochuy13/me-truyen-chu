/// Nội dung một chương sau khi đã giải mã.
///
/// - metruyenchu: không trả `next`/`previous` -> điều hướng qua select-list.
/// - metruyencv: trả sẵn `next`/`previous` -> dùng [nextId]/[prevId] trực tiếp.
class ChapterContent {
  final String id;
  final String bookId;
  final String name;
  final int index;
  final List<String> paragraphs;
  final bool isLocked;
  final String? nextId;
  final String? prevId;

  const ChapterContent({
    required this.id,
    required this.bookId,
    required this.name,
    required this.index,
    required this.paragraphs,
    required this.isLocked,
    this.nextId,
    this.prevId,
  });

  bool get isEmpty => paragraphs.isEmpty;

  /// Cùng chương, khác nội dung — dùng khi lọc chữ rác khỏi các đoạn văn.
  ChapterContent withParagraphs(List<String> paragraphs) => ChapterContent(
    id: id,
    bookId: bookId,
    name: name,
    index: index,
    paragraphs: paragraphs,
    isLocked: isLocked,
    nextId: nextId,
    prevId: prevId,
  );
}
