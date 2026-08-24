/// Một chương trong danh sách chương.
///
/// Model thuần dữ liệu — mỗi nguồn tự dịch qua `SourceMapper.chapter`.
class Chapter {
  final String id;
  final String name;
  final int index; // số thứ tự chương, 1-based
  final int wordCount;
  final int viewCount;
  final bool isLocked;

  const Chapter({
    required this.id,
    required this.name,
    required this.index,
    required this.wordCount,
    required this.viewCount,
    required this.isLocked,
  });
}

/// Mục rút gọn cho modal nhảy chương — đủ để điều hướng chương trước/sau.
class ChapterNavItem {
  final String id;
  final int number;
  final bool isLocked;

  /// Tên chương (nếu nguồn có) — để hiện kèm trong danh sách; rỗng thì thôi.
  final String name;

  const ChapterNavItem({
    required this.id,
    required this.number,
    required this.isLocked,
    this.name = '',
  });

  /// Rút gọn từ [Chapter] đã tải sẵn (vd danh sách ở trang chi tiết) để trình
  /// đọc dùng lại, khỏi gọi API lần nữa.
  factory ChapterNavItem.fromChapter(Chapter c) => ChapterNavItem(
    id: c.id,
    number: c.index,
    isLocked: c.isLocked,
    name: c.name,
  );

  ChapterNavItem withName(String value) => ChapterNavItem(
    id: id,
    number: number,
    isLocked: isLocked,
    name: value,
  );
}
