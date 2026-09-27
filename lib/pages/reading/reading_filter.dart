import '../../models/reading.dart';

/// Lọc "Đang đọc" theo tiến độ — thứ người dùng hay hỏi nhất khi tủ đã dài:
/// "truyện nào vừa ra chương?", "truyện nào còn dở?".
enum ReadingProgressFilter {
  all('Tất cả'),
  fresh('Có chương mới'),
  unfinished('Chưa đọc hết'),
  finished('Đã đọc hết');

  final String label;
  const ReadingProgressFilter(this.label);

  bool matches(Reading r) => switch (this) {
    all => true,
    fresh => r.freshChapters > 0,
    unfinished => r.remaining > 0,
    // Không biết tổng số chương thì không dám nói là đã đọc hết.
    finished => r.book.latestIndex > 0 && r.remaining == 0,
  };
}

enum ReadingSort {
  recent('Đọc gần đây'),
  fresh('Nhiều chương mới'),
  name('Tên A → Z');

  final String label;
  const ReadingSort(this.label);
}

/// Bộ lọc tab "Đang đọc". Lọc ngay trên máy: kho trả trọn danh sách trong một
/// trang (xem `MeTruyenApi.fetchReadings`) nên không có chuyện lọc thiếu.
class ReadingFilter {
  final ReadingProgressFilter progress;

  /// Id nguồn (`NovelSource.id`); rỗng = mọi nguồn.
  final String source;
  final ReadingSort sort;

  const ReadingFilter({
    this.progress = ReadingProgressFilter.all,
    this.source = '',
    this.sort = ReadingSort.recent,
  });

  bool get isActive =>
      progress != ReadingProgressFilter.all ||
      source.isNotEmpty ||
      sort != ReadingSort.recent;

  ReadingFilter copyWith({
    ReadingProgressFilter? progress,
    String? source,
    ReadingSort? sort,
  }) => ReadingFilter(
    progress: progress ?? this.progress,
    source: source ?? this.source,
    sort: sort ?? this.sort,
  );

  bool matches(Reading r) =>
      progress.matches(r) && (source.isEmpty || r.source == source);

  /// Lọc rồi xếp. [list] vào theo thứ tự kho (đọc gần nhất trước) — thứ tự đó
  /// chính là [ReadingSort.recent], và là mốc hoà cho hai kiểu xếp còn lại.
  List<Reading> apply(List<Reading> list) {
    final kept = [
      for (final r in list)
        if (matches(r)) r,
    ];
    return switch (sort) {
      ReadingSort.recent => kept,
      ReadingSort.fresh => _stableSorted(
        kept,
        (a, b) => b.freshChapters.compareTo(a.freshChapters),
      ),
      ReadingSort.name => _stableSorted(
        kept,
        (a, b) =>
            a.book.name.toLowerCase().compareTo(b.book.name.toLowerCase()),
      ),
    };
  }

  /// `List.sort` không hứa giữ thứ tự mục bằng nhau — hoà thì lùi về vị trí
  /// cũ, để hai truyện cùng số chương mới vẫn giữ "đọc gần nhất trước".
  static List<Reading> _stableSorted(
    List<Reading> list,
    int Function(Reading a, Reading b) compare,
  ) {
    final indexed = list.indexed.toList()
      ..sort((a, b) {
        final c = compare(a.$2, b.$2);
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
    return [for (final (_, r) in indexed) r];
  }
}

/// Các nguồn có mặt trong [list], giữ thứ tự xuất hiện — cho menu lọc nguồn.
List<String> readingSourcesOf(Iterable<Reading> list) =>
    {for (final r in list) r.source}.toList();
