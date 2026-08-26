import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'json.dart';
import 'source/novel_source.dart';

/// Chỗ đọc dở trong một chương.
///
/// Lưu **offset pixel**: nhảy thẳng tới một offset trong `ListView.builder` là
/// chính xác tuyệt đối, còn `maxScrollExtent` của danh sách dựng lười chỉ là
/// ước lượng — nhắm theo tỉ lệ sẽ dao động quanh chỗ đúng chứ không đứng yên.
///
/// Offset chỉ đúng khi chữ ngắt dòng y như lúc ghi, nên kèm [layout] — chữ ký
/// gộp cỡ chữ, giãn dòng, font và bề ngang màn hình — để nhận ra bố cục đã
/// đổi. Khi đó [ratio] được dùng để áng chừng thay vì mất luôn chỗ đọc.
class ReadingSpot {
  final double offset;
  final double ratio;
  final String layout;

  const ReadingSpot({
    required this.offset,
    required this.ratio,
    required this.layout,
  });

  /// Bố cục còn y nguyên -> dùng được [offset].
  bool fits(String layout) => layout.isNotEmpty && this.layout == layout;
}

/// Nơi cất chỗ đọc dở của từng chương.
///
/// Tách theo `NovelSource.id` vì id sách/chương của mỗi nguồn là không gian
/// riêng — trùng số là chuyện thường. Bảng bị cắt bớt theo kiểu LRU để
/// SharedPreferences không phình mãi.
///
/// Hình dạng dữ liệu: `{"<bookId>": {"<chapterId>": {"o": .., "t": ..}}}`
class ReadingProgressStore {
  ReadingProgressStore(this._sp);

  final SharedPreferences _sp;

  static const _kPrefix = 'reader_progress';
  static const _kOffset = 'o';
  static const _kRatio = 'r';
  static const _kLayout = 'l';
  static const _kSeenAt = 't';

  /// Số chương giữ lại — đủ cho vài chục bộ đang đọc dở.
  static const _maxEntries = 400;

  /// Chỗ đọc dở của chương, `null` nếu chưa từng đọc.
  ReadingSpot? spot(
    NovelSource source, {
    required String bookId,
    required String chapterId,
  }) {
    final entry = _chapters(_table(source)[bookId])?[chapterId];
    if (entry is! Map) return null;
    return ReadingSpot(
      offset: Json.decimal(entry[_kOffset]),
      ratio: Json.decimal(entry[_kRatio]).clamp(0, 1),
      layout: Json.text(entry[_kLayout]),
    );
  }

  Future<void> save(
    NovelSource source, {
    required String bookId,
    required String chapterId,
    required ReadingSpot spot,
  }) async {
    final table = _table(source);
    table[bookId] = <String, dynamic>{
      ...?_chapters(table[bookId]),
      chapterId: <String, dynamic>{
        _kOffset: _round(spot.offset, 1),
        _kRatio: _round(spot.ratio.clamp(0, 1), 4),
        _kLayout: spot.layout,
        _kSeenAt: DateTime.now().millisecondsSinceEpoch,
      },
    };
    await _sp.setString(_key(source), jsonEncode(_pruned(table)));
  }

  /// Bảng thô của [source], đúng hình dạng trong SharedPreferences — cho file
  /// sao lưu. Rỗng nghĩa là nguồn này chưa đọc dở chương nào.
  JsonMap exportTable(NovelSource source) => _table(source);

  /// Trộn bảng từ file sao lưu vào bảng của [source]: với mỗi chương giữ bản có
  /// dấu thời gian [_kSeenAt] **lớn hơn** — cùng luật "lấy cái mới nhất" như
  /// danh sách "Đang đọc". Trả về số chương được thêm hoặc thay.
  ///
  /// Không so [ReadingSpot.layout] ở đây: bố cục lệch thì [ReadingSpot.fits]
  /// tự phát hiện lúc mở chương và lùi về [ReadingSpot.ratio].
  Future<int> mergeTable(NovelSource source, JsonMap incoming) async {
    final table = _table(source);
    var changed = 0;
    for (final book in incoming.entries) {
      final theirChapters = _chapters(book.value);
      if (theirChapters == null || theirChapters.isEmpty) continue;
      final mine = _chapters(table[book.key]) ?? <String, dynamic>{};
      for (final chapter in theirChapters.entries) {
        final entry = chapter.value;
        if (entry is! Map) continue;
        final ours = mine[chapter.key];
        // Chưa có -> -1 để bản kia (dù `t` = 0) vẫn được nhận.
        final oursSeenAt = ours is Map ? Json.integer(ours[_kSeenAt]) : -1;
        if (Json.integer(entry[_kSeenAt]) <= oursSeenAt) continue;
        mine[chapter.key] = JsonMap.from(entry);
        changed++;
      }
      if (mine.isNotEmpty) table[book.key] = mine;
    }
    if (changed == 0) return 0;
    await _sp.setString(_key(source), jsonEncode(_pruned(table)));
    return changed;
  }

  static double _round(double v, int digits) =>
      double.parse(v.toStringAsFixed(digits));

  String _key(NovelSource source) => '${_kPrefix}_${source.id}';

  JsonMap _table(NovelSource source) {
    final raw = _sp.getString(_key(source)) ?? '';
    if (raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? JsonMap.from(decoded) : {};
    } on FormatException {
      return {}; // dữ liệu hỏng -> bỏ, ghi lại từ đầu
    }
  }

  static JsonMap? _chapters(dynamic v) => v is Map ? JsonMap.from(v) : null;

  /// Giữ [_maxEntries] chương được đụng tới gần nhất, bỏ phần còn lại.
  JsonMap _pruned(JsonMap table) {
    final all =
        <({String bookId, String chapterId, int seenAt, dynamic entry})>[
          for (final book in table.entries)
            for (final chapter in (_chapters(book.value) ?? const {}).entries)
              (
                bookId: book.key,
                chapterId: chapter.key,
                seenAt: chapter.value is Map
                    ? Json.integer((chapter.value as Map)[_kSeenAt])
                    : 0,
                entry: chapter.value,
              ),
        ];
    if (all.length <= _maxEntries) return table;

    all.sort((a, b) => b.seenAt.compareTo(a.seenAt));
    final kept = <String, JsonMap>{};
    for (final e in all.take(_maxEntries)) {
      (kept[e.bookId] ??= {})[e.chapterId] = e.entry;
    }
    return kept;
  }
}
