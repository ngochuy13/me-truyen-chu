import 'dart:convert';

import 'package:flutter/foundation.dart';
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
/// Báo cho người nghe (thanh điều hướng, màn Đang đọc) mỗi lần kho đổi — kho
/// bị ghi từ nhiều phía: đọc chương, trộn đồng bộ, lượt soát chương mới.
class LocalReadingsStore extends ChangeNotifier {
  LocalReadingsStore(this._sp);

  final SharedPreferences _sp;

  static const _kKey = 'local_readings';
  static const _maxEntries = 200;

  /// Đếm sẵn số truyện đang có chương mới: `build` của thanh điều hướng chạy
  /// mỗi khung hình, không thể giải mã 200 mục JSON mỗi lần.
  int? _freshCount;

  /// Đếm sẵn số truyện đang giấu — cùng lý do với [_freshCount]: thanh "Đang
  /// ẩn N truyện" nằm trong `build` của màn Đang đọc.
  int? _hiddenCount;

  /// Số truyện có chương mới chưa xem — con số trên chấm đỏ tab "Đang đọc".
  ///
  /// Không tính truyện đang giấu: giấu rồi mà chấm đỏ vẫn nhấp nháy vì nó thì
  /// người dùng mở tab ra chẳng thấy gì, đúng kiểu chấm đỏ nói dối.
  int get freshCount =>
      _freshCount ??= all().where((r) => r.freshChapters > 0).length;

  /// Số truyện đang bị giấu khỏi danh sách.
  int get hiddenCount => _hiddenCount ??= _raw().where(_isHidden).length;

  /// Mục đã xoá — bia mộ, không phải truyện. Mọi lối đọc kho đều bỏ qua nó;
  /// chỉ [exportRaw] và các hàm trộn còn nhìn thấy, vì đó mới là chỗ cần biết
  /// "truyện này đã bị xoá rồi, đừng kéo về nữa".
  static bool _isDeleted(Map<String, dynamic> m) => m['deleted'] == true;

  static bool _isHidden(Map<String, dynamic> m) =>
      m['hidden'] == true && !_isDeleted(m);

  /// Toàn bộ "Đang đọc" của **mọi nguồn**, mới nhất trước.
  ///
  /// Bỏ truyện đang giấu, trừ khi [includeHidden]. Lọc ngay ở kho chứ không để
  /// từng màn tự lọc: kho này là nguồn sự thật cho cả tab "Đang đọc", chấm đỏ
  /// lẫn lượt soát chương mới — sót một chỗ là chỗ đó lộ lại truyện đã giấu.
  List<Reading> all({bool includeHidden = false}) => [
    for (final m in _raw())
      if (!_isDeleted(m) && (includeHidden || m['hidden'] != true))
        _toReading(m),
  ];

  /// Riêng các truyện đang giấu, mới nhất trước — cho nhóm "Đang ẩn N truyện".
  List<Reading> hiddenList() => [
    for (final m in _raw())
      if (_isHidden(m)) _toReading(m),
  ];

  /// "Đang đọc" riêng của một nguồn, mới nhất trước.
  List<Reading> list(NovelSource source, {bool includeHidden = false}) => [
    for (final m in _raw())
      if (m['source'] == source.id &&
          !_isDeleted(m) &&
          (includeHidden || m['hidden'] != true))
        _toReading(m),
  ];

  /// Giấu / hiện lại một truyện trong danh sách "Đang đọc".
  ///
  /// Trả về `false` khi không có gì đổi (truyện không có trong kho, hoặc đã ở
  /// đúng trạng thái đó).
  Future<bool> setHidden(String sourceId, String bookId, bool hidden) =>
      _setShelfFlag(sourceId, bookId, 'hidden', hidden);

  /// Xoá / phục hồi một truyện khỏi danh sách "Đang đọc".
  ///
  /// Mạnh hơn [setHidden]: mục đã xoá không còn ở nhóm "Đang ẩn" nữa. Bản ghi
  /// **không bị bốc khỏi kho** mà ở lại làm bia mộ — xem [Reading.deleted].
  ///
  /// Trả về `false` khi không có gì đổi (truyện không có trong kho, hoặc đã ở
  /// đúng trạng thái đó).
  Future<bool> setDeleted(String sourceId, String bookId, bool deleted) =>
      _setShelfFlag(sourceId, bookId, 'deleted', deleted);

  /// Lật một cờ trạng thái tủ (`hidden` / `deleted`) của một mục.
  ///
  /// Hai cờ dùng chung một dấu `hiddenAt`: chúng nói cùng một chuyện — "người
  /// dùng vừa dọn danh sách lúc T" — nên phải trộn theo cùng một trục, tách
  /// hai dấu thì lượt xoá ở máy này bị lượt hiện-lại cũ ở máy kia đè mất.
  Future<bool> _setShelfFlag(
    String sourceId,
    String bookId,
    String flag,
    bool on,
  ) async {
    final items = _raw();
    final slot = items.indexWhere(
      (m) => m['source'] == sourceId && m['bookId'] == bookId,
    );
    if (slot < 0) return false;
    final m = items[slot];
    if ((m[flag] == true) == on) return false;
    m[flag] = on;
    m['hiddenAt'] = _nextStamp(Json.integer(m['hiddenAt']));
    await _save(items);
    return true;
  }

  /// Dấu mới cho một lượt đổi trạng thái giấu — **luôn tiến**.
  ///
  /// Bấm ẩn rồi bấm hiện lại trong cùng một mili-giây (hoặc đồng hồ máy chạy
  /// lùi) mà hai dấu bằng nhau thì luật hoà "giấu thắng" sẽ nuốt mất lượt hiện
  /// lại.
  static int _nextStamp(int previous) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return now > previous ? now : previous + 1;
  }

  /// Tiến độ của một truyện thuộc [source], `null` nếu chưa đọc.
  Reading? progress(NovelSource source, String bookId) {
    for (final m in _raw()) {
      if (m['source'] == source.id && m['bookId'] == bookId) {
        // Đã xoá thì coi như chưa đọc: nút "Đọc tiếp" ở trang chi tiết mà vẫn
        // sáng sau khi người dùng xoá thì cái xoá đó chẳng xoá được gì.
        return _isDeleted(m) ? null : _toReading(m);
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
      } else {
        // Bản từ máy chủ không mang cờ giấu (API của nguồn không biết khái
        // niệm đó) nên phải trộn theo trục riêng, không thì đăng nhập một cái
        // là mọi truyện đã giấu hiện lại hết.
        final merged = _mergeEntry(items[slot], src, s);
        if (merged != null) items[slot] = merged;
      }
    }
    items.sort(_byNewest);
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _save(items);
  }

  /// Bản thô của cả kho, đúng hình dạng đang nằm trong SharedPreferences.
  ///
  /// Dùng cho file sao lưu: giữ nguyên cả `book` đã nhúng nên máy đích dựng lại
  /// được tủ truyện mà không phải gọi mạng lần nào.
  List<Map<String, dynamic>> exportRaw() => _raw();

  /// Trộn bản thô từ file sao lưu (máy khác) vào kho. Luật y hệt [merge]: mỗi
  /// cặp `(source, bookId)` giữ bản có `updatedAt` **mới nhất**, còn cờ giấu đi
  /// theo dấu riêng của nó (xem [_mergeEntry]). Mục lạ được chuẩn hoá qua
  /// [_toReading]/[_toMap] nên rác trong file không lọt vào kho.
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
      } else {
        final merged = _mergeEntry(items[slot], src, incomingReading);
        if (merged != null) {
          items[slot] = merged;
          changed++;
        }
      }
    }
    if (changed == 0) return 0;
    items.sort(_byNewest);
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _save(items);
    return changed;
  }

  Future<void> _upsert({
    required String sourceId,
    required Story book,
    required String chapterId,
    required int chapterIndex,
    required DateTime updatedAt,
  }) async {
    final items = _raw();
    final slot = items.indexWhere(
      (m) => m['source'] == sourceId && m['bookId'] == book.id,
    );
    // Đọc tới đâu thì mốc "đã thấy" nhảy tới đó — huy hiệu chương mới tắt.
    // Nguồn không cho tổng số chương (0) thì **giữ mốc cũ**, đừng xoá: mất mốc
    // là lượt soát sau phải dựng lại từ đầu và im lặng mất một vòng.
    final seen = book.latestIndex > 0
        ? book.latestIndex
        : (slot < 0 ? 0 : Json.integer(items[slot]['seenLatest']));
    // Đọc lại một truyện đã giấu là tự nó hiện lại: người dùng đang đọc mà
    // danh sách "Đang đọc" không có nó thì lần mở app sau họ mất dấu. Dấu vẫn
    // phải tiến, không thì máy kia giấu lại ở vòng đồng bộ sau.
    final wasHidden =
        slot >= 0 && (items[slot]['hidden'] == true || _isDeleted(items[slot]));
    final hiddenAt = slot < 0 ? 0 : Json.integer(items[slot]['hiddenAt']);
    if (slot >= 0) items.removeAt(slot);
    items.insert(0, {
      'source': sourceId,
      'bookId': book.id,
      'chapterId': chapterId,
      'chapterIndex': chapterIndex,
      'updatedAt': updatedAt.toIso8601String(),
      'seenLatest': seen,
      'hidden': false,
      'deleted': false,
      'hiddenAt': wasHidden ? _nextStamp(hiddenAt) : hiddenAt,
      'book': book.toStore(),
    });
    if (items.length > _maxEntries) {
      items.removeRange(_maxEntries, items.length);
    }
    await _save(items);
  }

  /// Các mục đáng đi hỏi nguồn xem đã ra chương mới chưa — mới đọc trước, bỏ
  /// mục vừa hỏi cách đây chưa quá [ttl].
  ///
  /// Kho dài tới 200 mục trải trên hàng chục site: hỏi hết mỗi lần mở tab là tự
  /// đánh sập mình. [limit] + [ttl] giữ mỗi lượt soát ở mức vài chục request
  /// cách nhau nửa tiếng.
  List<Reading> dueForCheck({
    required Duration ttl,
    int limit = 20,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final out = <Reading>[];
    for (final m in _raw()) {
      if (out.length >= limit) break;
      // Truyện đã giấu/đã xoá thì không đi hỏi: tốn request cho một dòng không
      // hiện ra, mà huy hiệu chương mới của nó cũng không ai thấy.
      if (m['hidden'] == true || _isDeleted(m)) continue;
      final checked = Json.date(m['checkedAt']);
      if (checked != null && at.difference(checked) < ttl) continue;
      final r = _toReading(m);
      if (r.bookId.isEmpty || r.source.isEmpty) continue;
      out.add(r);
    }
    return out;
  }

  /// Ghi kết quả một lượt hỏi nguồn: đóng dấu giờ hỏi + cập nhật tổng số
  /// chương. Trả `true` khi truyện **vừa có thêm chương** so với mốc đã thấy.
  ///
  /// [latest] `<= 0` là hỏi hụt (site lỗi, hoặc nguồn không cho tổng số
  /// chương): vẫn đóng dấu giờ để lượt sau lùi lại, nhưng không đụng số liệu —
  /// site chết mà cứ hỏi lại mỗi lần mở tab thì lượt soát nào cũng chờ nó.
  Future<bool> noteLatest(
    String sourceId,
    String bookId,
    int latest, {
    DateTime? now,
  }) async {
    final items = _raw();
    final slot = items.indexWhere(
      (m) => m['source'] == sourceId && m['bookId'] == bookId,
    );
    if (slot < 0) return false;
    final m = items[slot];
    m['checkedAt'] = (now ?? DateTime.now()).toIso8601String();
    var fresh = false;
    if (latest > 0) {
      final book = m['book'] is Map
          ? JsonMap.from(m['book'] as Map)
          : <String, dynamic>{};
      book['latest'] = latest;
      m['book'] = book;
      final seen = Json.integer(m['seenLatest']);
      if (seen <= 0) {
        // Lần đầu biết tổng số chương thì lấy làm mốc rồi im: không mốc mà báo
        // thì hoá ra báo cả những chương vốn nằm đó từ trước.
        m['seenLatest'] = latest;
      } else {
        fresh = latest > seen;
      }
    }
    await _save(items);
    return fresh;
  }

  /// Đánh dấu đã xem hết chỗ mới của một truyện — mốc "đã thấy" nhảy lên bằng
  /// tổng số chương đang biết.
  ///
  /// Gọi khi người dùng **mở truyện ra**, không đợi đọc xong chương: đã nhìn
  /// thấy danh sách chương rồi mà huy hiệu vẫn đỏ thì lần sau không ai tin nó.
  Future<void> markSeen(String sourceId, String bookId) async {
    final items = _raw();
    final slot = items.indexWhere(
      (m) => m['source'] == sourceId && m['bookId'] == bookId,
    );
    if (slot < 0) return;
    final m = items[slot];
    final latest = m['book'] is Map
        ? Json.integer(JsonMap.from(m['book'] as Map)['latest'])
        : 0;
    if (latest <= 0 || Json.integer(m['seenLatest']) >= latest) return;
    m['seenLatest'] = latest;
    await _save(items);
  }

  /// Chỗ ghi duy nhất của kho: lưu, bỏ số đếm đã tính sẵn, rồi báo người nghe.
  Future<void> _save(List<Map<String, dynamic>> items) async {
    await _sp.setString(_kKey, jsonEncode(items));
    _freshCount = null;
    _hiddenCount = null;
    notifyListeners();
  }

  static Map<String, dynamic> _toMap(String sourceId, Reading r) => {
    'source': sourceId,
    'bookId': r.bookId,
    'chapterId': r.chapterId,
    'chapterIndex': r.chapterIndex,
    'updatedAt': r.updatedAt?.toIso8601String(),
    'seenLatest': r.seenLatest,
    'hidden': r.hidden,
    'deleted': r.deleted,
    'hiddenAt': r.hiddenAt,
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

  /// Trộn [incoming] vào mục đã có [current]. Trả `null` khi không có gì đổi.
  ///
  /// **Hai trục độc lập:** tiến độ đọc đi theo `updatedAt`, còn cặp cờ dọn tủ
  /// (giấu + xoá) đi theo `hiddenAt`. Máy A đọc thêm mười chương còn máy B
  /// giấu truyện đó thì kết quả phải là *cả hai* — gộp chung một dấu thì lượt
  /// nào tới sau cũng xoá việc của lượt kia. Hoà dấu dọn tủ (gói của bản app
  /// cũ, chưa có dấu) thì *dọn* thắng: bên kia đã cố ý dọn danh sách, máy này
  /// chỉ là chưa nghe tin. Riêng luật hoà này giữ cho bia mộ không bị chính
  /// bản đồng bộ từ máy chủ đào lên lại ngay vòng sau.
  static Map<String, dynamic>? _mergeEntry(
    Map<String, dynamic> current,
    String sourceId,
    Reading incoming,
  ) {
    final local = _toReading(current);
    final takeIncoming = _newer(incoming, local);
    final (hidden, deleted, hiddenAt) = incoming.hiddenAt > local.hiddenAt
        ? (incoming.hidden, incoming.deleted, incoming.hiddenAt)
        : incoming.hiddenAt < local.hiddenAt
        ? (local.hidden, local.deleted, local.hiddenAt)
        : (
            local.hidden || incoming.hidden,
            local.deleted || incoming.deleted,
            local.hiddenAt,
          );
    if (!takeIncoming &&
        hidden == local.hidden &&
        deleted == local.deleted &&
        hiddenAt == local.hiddenAt) {
      return null;
    }
    return _toMap(sourceId, takeIncoming ? incoming : local)
      ..addAll({'hidden': hidden, 'deleted': deleted, 'hiddenAt': hiddenAt});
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
    seenLatest: Json.integer(m['seenLatest']),
    hidden: m['hidden'] == true,
    deleted: _isDeleted(m),
    hiddenAt: Json.integer(m['hiddenAt']),
    book: m['book'] is Map
        ? Story.fromStore(JsonMap.from(m['book']))
        : Story.unknown,
  );
}
