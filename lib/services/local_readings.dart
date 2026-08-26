import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/reading.dart';
import '../models/story.dart';
import 'json.dart';
import 'source/novel_source.dart';

/// Danh sách "Đang đọc" **cục bộ, dùng chung cho mọi nguồn**.
///
/// Trước đây kho này tách theo từng `NovelSource.id` — mỗi nguồn một không
/// gian id riêng — và chỉ là chỗ đỡ cho nguồn không đồng bộ máy chủ. Giờ nó là
/// nguồn sự thật duy nhất cho mọi nguồn: bất kể đọc truyện từ nguồn nào, cũng
/// được ghi vào một kho chung. Mỗi mục gắn `NovelSource.id` của nguồn mà truyện
/// thuộc về — cùng một bookId ở hai nguồn khác nhau là hai bản ghi khác nhau.
/// Nhờ vậy tab "Đang đọc" hiển thị chung mọi nguồn, không còn phụ thuộc tài
/// khoản hay nguồn đang chọn.
///
/// Mới đọc nằm đầu danh sách; bảng bị cắt theo kiểu LRU để SharedPreferences
/// không phình.
class LocalReadingsStore {
  LocalReadingsStore(this._sp);

  final SharedPreferences _sp;

  static const _kKey = 'local_readings';
  static const _maxEntries = 200;

  /// Toàn bộ "Đang đọc" của **mọi nguồn**, mới nhất trước.
  List<Reading> all() => _raw().map(_toReading).toList();

  /// "Đang đọc" riêng của một nguồn, mới nhất trước.
  List<Reading> list(NovelSource source) =>
      _raw().where((m) => m['source'] == source.id).map(_toReading).toList();

  /// Tiến độ của một truyện thuộc [source], `null` nếu chưa đọc.
  Reading? progress(NovelSource source, String bookId) {
    for (final m in _raw()) {
      if (m['source'] == source.id && m['bookId'] == bookId) {
        return _toReading(m);
      }
    }
    return null;
  }

  /// Ghi nhận vừa đọc [chapterIndex] của [book] ở [source]. Đưa truyện lên
  /// đầu, cập nhật chương, và cắt bớt mục cũ nếu vượt hạn mức.
  Future<void> record(
    NovelSource source, {
    required Story book,
    required String chapterId,
    required int chapterIndex,
  }) async {
    if (book.id.isEmpty) return;
    await _upsert(
      sourceId: source.id,
      book: book,
      chapterId: chapterId,
      chapterIndex: chapterIndex,
      updatedAt: DateTime.now(),
    );
  }

  /// Trộn danh sách đọc từ máy chủ của [source] (thiết bị khác) vào kho cục
  /// bộ. Với mỗi cặp `(source, bookId)` giữ bản có [Reading.updatedAt] **mới
  /// nhất** — "luôn lấy cái mới nhất"; bản chỉ có trên máy chủ thì thêm vào,
  /// bản chỉ có cục bộ thì giữ nguyên.
  Future<void> merge(NovelSource source, List<Reading> server) async {
    final items = _raw();
    for (final s in server) {
      if (s.bookId.isEmpty) continue;
      final src = s.source.isNotEmpty ? s.source : source.id;
      final slot = items.indexWhere(
        (m) => m['source'] == src && m['bookId'] == s.bookId,
      );
      if (slot < 0) {
        items.add(_toMap(src, s));
      } else if (_newer(s, _toReading(items[slot]))) {
        items[slot] = _toMap(src, s);
      }
    }
    items.sort(_byNewest);
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _sp.setString(_kKey, jsonEncode(items));
  }

  /// Bản thô của cả kho, đúng hình dạng đang nằm trong SharedPreferences.
  ///
  /// Dùng cho file sao lưu: giữ nguyên cả `book` đã nhúng nên máy đích dựng lại
  /// được tủ truyện mà không phải gọi mạng lần nào.
  List<Map<String, dynamic>> exportRaw() => _raw();

  /// Trộn bản thô từ file sao lưu (máy khác) vào kho. Luật y hệt [merge]: mỗi
  /// cặp `(source, bookId)` giữ bản có `updatedAt` **mới nhất**. Mục lạ được
  /// chuẩn hoá qua [_toReading]/[_toMap] nên rác trong file không lọt vào kho.
  ///
  /// Trả về số mục thực sự được thêm hoặc thay.
  Future<int> mergeRaw(List<Map<String, dynamic>> incoming) async {
    final items = _raw();
    var changed = 0;
    for (final m in incoming) {
      final src = Json.text(m['source']);
      final bookId = Json.text(m['bookId']);
      if (src.isEmpty || bookId.isEmpty) continue;
      final slot = items.indexWhere(
        (e) => e['source'] == src && e['bookId'] == bookId,
      );
      final incomingReading = _toReading(m);
      if (slot < 0) {
        items.add(_toMap(src, incomingReading));
        changed++;
      } else if (_newer(incomingReading, _toReading(items[slot]))) {
        items[slot] = _toMap(src, incomingReading);
        changed++;
      }
    }
    if (changed == 0) return 0;
    items.sort(_byNewest);
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _sp.setString(_kKey, jsonEncode(items));
    return changed;
  }

  Future<void> _upsert({
    required String sourceId,
    required Story book,
    required String chapterId,
    required int chapterIndex,
    required DateTime updatedAt,
  }) async {
    final items = _raw()
      ..removeWhere((m) => m['source'] == sourceId && m['bookId'] == book.id);
    items.insert(0, {
      'source': sourceId,
      'bookId': book.id,
      'chapterId': chapterId,
      'chapterIndex': chapterIndex,
      'updatedAt': updatedAt.toIso8601String(),
      'book': book.toStore(),
    });
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _sp.setString(_kKey, jsonEncode(items));
  }

  static Map<String, dynamic> _toMap(String sourceId, Reading r) => {
    'source': sourceId,
    'bookId': r.bookId,
    'chapterId': r.chapterId,
    'chapterIndex': r.chapterIndex,
    'updatedAt': r.updatedAt?.toIso8601String(),
    'book': r.book.toStore(),
  };

  /// Bản [a] có đáng thay thế [b] không — chỉ khi mới hơn (theo `updatedAt`).
  static bool _newer(Reading a, Reading b) {
    final ta = a.updatedAt;
    final tb = b.updatedAt;
    if (ta == null) return tb == null;
    if (tb == null) return true;
    return ta.isAfter(tb);
  }

  static int _byNewest(Map<String, dynamic> a, Map<String, dynamic> b) {
    final ta = Json.date(a['updatedAt']);
    final tb = Json.date(b['updatedAt']);
    if (ta == null) return tb == null ? 0 : 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  }

  List<Map<String, dynamic>> _raw() {
    final raw = _sp.getString(_kKey) ?? '';
    if (raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List
          ? decoded.whereType<Map>().map(JsonMap.from).toList()
          : [];
    } on FormatException {
      return []; // dữ liệu hỏng -> bỏ, ghi lại từ đầu
    }
  }

  static Reading _toReading(Map<String, dynamic> m) => Reading(
    source: Json.text(m['source']),
    bookId: Json.text(m['bookId']),
    chapterId: Json.text(m['chapterId']),
    chapterIndex: Json.integer(m['chapterIndex']),
    updatedAt: Json.date(m['updatedAt']),
    book: m['book'] is Map
        ? Story.fromStore(JsonMap.from(m['book']))
        : Story.unknown,
  );
}
