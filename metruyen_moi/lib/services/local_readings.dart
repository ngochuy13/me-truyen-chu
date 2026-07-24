import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/reading.dart';
import '../models/story.dart';
import 'json.dart';
import 'source/novel_source.dart';

/// Danh sách "Đang đọc" **lưu cục bộ** cho nguồn không đồng bộ máy chủ
/// (`readingSync = false`). Nhờ đó tab "Đang đọc" của mọi nguồn trông như
/// nhau — nguồn nào server tự giữ lịch sử thì đọc từ server, nguồn nào không
/// thì đọc từ đây.
///
/// Tách theo `NovelSource.id` (mỗi nguồn một không gian id riêng). Mới đọc nằm
/// đầu danh sách; bảng bị cắt theo kiểu LRU để SharedPreferences không phình.
///
/// Mỗi mục lưu kèm ảnh chụp gọn của truyện ([Story.toStore]) để render thẻ
/// "Đang đọc" mà khỏi gọi mạng lại.
class LocalReadingsStore {
  LocalReadingsStore(this._sp);

  final SharedPreferences _sp;

  static const _kPrefix = 'local_readings';
  static const _maxEntries = 200;

  String _key(NovelSource source) => '${_kPrefix}_${source.id}';

  /// Danh sách đang đọc, **mới nhất trước**.
  List<Reading> list(NovelSource source) =>
      _raw(source).map(_toReading).toList();

  /// Tiến độ của một truyện, `null` nếu chưa đọc.
  Reading? progress(NovelSource source, String bookId) {
    for (final m in _raw(source)) {
      if (m['bookId'] == bookId) return _toReading(m);
    }
    return null;
  }

  /// Ghi nhận vừa đọc [chapterIndex] của [book]. Đưa truyện lên đầu, cập nhật
  /// chương, và cắt bớt mục cũ nếu vượt hạn mức.
  Future<void> record(
    NovelSource source, {
    required Story book,
    required String chapterId,
    required int chapterIndex,
  }) async {
    if (book.id.isEmpty) return;
    final items = _raw(source)..removeWhere((m) => m['bookId'] == book.id);
    items.insert(0, {
      'bookId': book.id,
      'chapterId': chapterId,
      'chapterIndex': chapterIndex,
      'updatedAt': DateTime.now().toIso8601String(),
      'book': book.toStore(),
    });
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _sp.setString(_key(source), jsonEncode(items));
  }

  List<Map<String, dynamic>> _raw(NovelSource source) {
    final raw = _sp.getString(_key(source)) ?? '';
    if (raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded.whereType<Map>().map(JsonMap.from).toList() : [];
    } on FormatException {
      return []; // dữ liệu hỏng -> bỏ, ghi lại từ đầu
    }
  }

  static Reading _toReading(Map<String, dynamic> m) => Reading(
    bookId: Json.text(m['bookId']),
    chapterId: Json.text(m['chapterId']),
    chapterIndex: Json.integer(m['chapterIndex']),
    updatedAt: Json.date(m['updatedAt']),
    book: m['book'] is Map
        ? Story.fromStore(JsonMap.from(m['book']))
        : Story.unknown,
  );
}
