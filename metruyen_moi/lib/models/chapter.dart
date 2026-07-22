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

  const ChapterNavItem({
    required this.id,
    required this.number,
    required this.isLocked,
  });
}
