/// Nội dung một chương sau khi đã giải mã.
class ChapterContent {
  final int id;
  final String name;
  final int index;
  final List<String> paragraphs;
  final bool isLocked;
  final int? nextId;
  final int? prevId;

  const ChapterContent({
    required this.id,
    required this.name,
    required this.index,
    required this.paragraphs,
    required this.isLocked,
    required this.nextId,
    required this.prevId,
  });

  bool get isEmpty => paragraphs.isEmpty;
}
