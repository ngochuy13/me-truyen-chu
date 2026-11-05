import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, immutable;
import 'package:shared_preferences/shared_preferences.dart';

import 'json.dart';
import 'reading_progress.dart';
import 'source/novel_source.dart';

/// Một dấu trang: một đoạn văn cụ thể trong một chương.
@immutable
class Bookmark {
  /// Mốc tạo (millis) — vừa là khoá xoá, vừa để sắp theo thời gian.
  final int createdAt;
  final String chapterId;
  final int chapterIndex;
  final String chapterName;

  /// Chỉ số đoạn văn trong chương (0 = đoạn đầu).
  final int paragraph;

  /// Vài chục chữ đầu của đoạn — để nhận ra dấu trang trong danh sách.
  final String snippet;

  /// Chỗ cuộn lúc đánh dấu — mở lại dấu trang là quay về đúng chỗ này.
  final ReadingSpot spot;

  const Bookmark({
    required this.createdAt,
    required this.chapterId,
    required this.chapterIndex,
    required this.chapterName,
    required this.paragraph,
    required this.snippet,
    required this.spot,
  });

  /// Độ dài tối đa của [snippet].
  static const snippetLength = 90;

  static String snippetOf(String paragraph) {
    final text = paragraph.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length <= snippetLength) return text;
    return '${text.substring(0, snippetLength).trimRight()}…';
  }

  Map<String, Object> toJson() => {
    't': createdAt,
    'c': chapterId,
    'i': chapterIndex,
    'n': chapterName,
    'p': paragraph,
    's': snippet,
    'o': spot.offset,
    'r': spot.ratio,
    'l': spot.layout,
  };

  static Bookmark? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final chapterId = Json.text(raw['c']);
    if (chapterId.isEmpty) return null;
    return Bookmark(
      createdAt: Json.integer(raw['t']),
      chapterId: chapterId,
      chapterIndex: Json.integer(raw['i']),
      chapterName: Json.text(raw['n']),
      paragraph: Json.integer(raw['p']),
      snippet: Json.text(raw['s']),
      spot: ReadingSpot(
        offset: Json.decimal(raw['o']),
        ratio: Json.decimal(raw['r']).clamp(0, 1).toDouble(),
        layout: Json.text(raw['l']),
      ),
    );
  }
}

/// Kho dấu trang, tách theo nguồn + truyện (id truyện của mỗi nguồn là không
/// gian riêng, trùng số là chuyện thường).
///
/// TODO(sync): chưa đi qua sao lưu/đồng bộ — muốn đồng bộ thì phải có bia mộ
/// cho lượt xoá, kẻo vòng sync sau kéo dấu trang đã xoá về lại.
class BookmarkStore {
  BookmarkStore(this._sp);

  final SharedPreferences _sp;

  static const _kKey = 'reader_bookmarks';

  /// Mỗi truyện giữ tối đa chừng này dấu trang (bỏ cái cũ nhất).
  static const maxPerBook = 200;

  /// Tăng mỗi lần kho đổi — để sheet dấu trang đang mở vẽ lại.
  final ValueNotifier<int> revision = ValueNotifier(0);

  static String _bookKey(NovelSource source, String bookId) =>
      '${source.id}|$bookId';

  /// Dấu trang của một truyện, theo thứ tự chương rồi tới đoạn.
  List<Bookmark> of(NovelSource source, String bookId) {
    final raw = _all()[_bookKey(source, bookId)];
    if (raw is! List) return const [];
    final list = raw.map(Bookmark.fromJson).whereType<Bookmark>().toList()
      ..sort((a, b) {
        final byChapter = a.chapterIndex.compareTo(b.chapterIndex);
        return byChapter != 0 ? byChapter : a.paragraph.compareTo(b.paragraph);
      });
    return list;
  }

  /// Thêm một dấu trang. Đã có dấu ở đúng đoạn đó thì thay bằng bản mới.
  Future<void> add(NovelSource source, String bookId, Bookmark mark) async {
    final kept =
        of(source, bookId)
            .where(
              (b) =>
                  b.chapterId != mark.chapterId ||
                  b.paragraph != mark.paragraph,
            )
            .toList()
          ..add(mark)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await _write(source, bookId, kept.take(maxPerBook).toList());
  }

  Future<void> remove(NovelSource source, String bookId, Bookmark mark) =>
      _write(source, bookId, [
        for (final b in of(source, bookId))
          if (b.createdAt != mark.createdAt) b,
      ]);

  Map<String, Object?> _all() {
    final raw = _sp.getString(_kKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final v = jsonDecode(raw);
      return v is Map ? Map<String, Object?>.from(v) : {};
    } on FormatException {
      return {}; // prefs hỏng -> coi như chưa có dấu trang
    }
  }

  Future<void> _write(
    NovelSource source,
    String bookId,
    List<Bookmark> marks,
  ) async {
    final all = _all();
    final key = _bookKey(source, bookId);
    if (marks.isEmpty) {
      all.remove(key);
    } else {
      all[key] = [for (final m in marks) m.toJson()];
    }
    await _sp.setString(_kKey, jsonEncode(all));
    revision.value++;
  }
}
