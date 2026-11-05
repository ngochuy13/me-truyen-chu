import '../../models/chapter.dart';
import '../../utils/vietnamese.dart';

/// Lọc mục lục theo ô tìm: gõ số thì khớp số chương (chương đúng số đó lên
/// đầu), gõ chữ thì khớp tên chương — không phân biệt dấu, hoa/thường.
List<ChapterNavItem> searchChapters(List<ChapterNavItem> nav, String query) {
  final q = query.trim();
  if (q.isEmpty) return nav;
  final number = int.tryParse(q);
  if (number != null) {
    final exact = <ChapterNavItem>[];
    final partial = <ChapterNavItem>[];
    for (final c in nav) {
      if (c.number == number) {
        exact.add(c);
      } else if ('${c.number}'.contains(q)) {
        partial.add(c);
      }
    }
    return [...exact, ...partial];
  }
  final needle = foldForMatch(q);
  if (needle.isEmpty) return nav;
  return [
    for (final c in nav)
      if (foldForMatch(c.name).contains(needle)) c,
  ];
}

/// Chương đúng số [query] (nếu ô tìm là một con số có trong mục lục) — để
/// bấm Enter là nhảy thẳng tới.
ChapterNavItem? chapterByNumber(List<ChapterNavItem> nav, String query) {
  final number = int.tryParse(query.trim());
  if (number == null) return null;
  for (final c in nav) {
    if (c.number == number) return c;
  }
  return null;
}
