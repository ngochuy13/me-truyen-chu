import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/category.dart';
import '../models/epub_settings.dart';
import '../theme/reader/reader_settings.dart';
import 'api_types.dart';
import 'local_readings.dart';
import 'reading_progress.dart';
import 'source/novel_source.dart';
import 'source/source_registry.dart';

/// Lưu/đọc tuỳ chọn người dùng (bộ lọc, cỡ chữ, phiên) qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kStatus = 'filter_status';
  static const _kSex = 'filter_sex';
  static const _kSort = 'filter_sort';
  static const _kCategoryId = 'filter_category_id';
  static const _kCategoryName = 'filter_category_name';
  static const _kFontSize = 'reader_font_size';
  static const _kLineHeight = 'reader_line_height';
  static const _kThemeId = 'reader_theme_id';
  static const _kFontId = 'reader_font_id';
  static const _kLegacyThemeIndex = 'reader_theme'; // bản cũ lưu theo chỉ số
  static const _kToken = 'auth_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kUserId = 'auth_user_id';
  static const _kSource = 'backend'; // giữ khoá cũ để không mất lựa chọn
  static const _kEpubEnabled = 'epub_auto_download';
  static const _kEpubPath = 'epub_download_path';
  static const _kSearchHistory = 'search_history';
  // Khoá mới và cũ của danh sách "Đang đọc" cục bộ (để di chuyển dữ liệu cũ).
  static const _kLocalReadings = 'local_readings';
  static const _kLegacyReadingsPrefix = 'local_readings_';

  static Future<Prefs> load() async {
    final sp = await SharedPreferences.getInstance();
    await _migrateLocalReadings(sp);
    return Prefs._(sp);
  }

  /// Di chuyển một lần kho "Đang đọc" cũ (tách theo từng nguồn
  /// `local_readings_<sourceId>`) sang kho chung dùng cho mọi nguồn
  /// (`local_readings`). Mỗi mục gắn thêm `source` để biết truyện thuộc nguồn
  /// nào. Kho mới đã tồn tại (dù rỗng) thì coi là đã di chuyển, bỏ qua.
  static Future<void> _migrateLocalReadings(SharedPreferences sp) async {
    if (sp.containsKey(_kLocalReadings)) return;
    final items = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final s in SourceRegistry.all) {
      final raw = sp.getString('$_kLegacyReadingsPrefix${s.id}');
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! List) continue;
        for (final m in decoded.whereType<Map>()) {
          final map = Map<String, dynamic>.from(m);
          final bookId = map['bookId']?.toString() ?? '';
          if (bookId.isEmpty) continue;
          if (!seen.add('${s.id}|$bookId')) continue;
          map['source'] = s.id;
          items.add(map);
        }
      } on FormatException {
        // Dữ liệu cũ hỏng -> bỏ, không chặn khởi động.
      }
    }
    if (items.isEmpty) return; // không có gì để di chuyển
    items.sort((a, b) {
      final ta = DateTime.tryParse(a['updatedAt']?.toString() ?? '');
      final tb = DateTime.tryParse(b['updatedAt']?.toString() ?? '');
      if (ta == null) return tb == null ? 0 : 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    });
    await sp.setString(_kLocalReadings, jsonEncode(items));
    // Xoá khoá cũ để không di chuyển lại vào lần chạy sau.
    for (final s in SourceRegistry.all) {
      await sp.remove('$_kLegacyReadingsPrefix${s.id}');
    }
  }

  // ----- Lịch sử tìm kiếm -----

  /// Số từ khoá tối đa giữ trong lịch sử tìm.
  static const maxSearchHistory = 8;

  /// Các từ khoá tìm gần đây, mới nhất trước.
  List<String> get searchHistory =>
      _sp.getStringList(_kSearchHistory) ?? const [];

  /// Ghép [query] vào đầu danh sách [current] — bỏ trùng (case-insensitive),
  /// giới hạn [maxSearchHistory]. Dùng chung cho lịch sử trong bộ nhớ và trên
  /// đĩa để hai bản không lệch nhau.
  static List<String> mergeSearchHistory(List<String> current, String query) {
    final q = query.trim();
    if (q.isEmpty) return current;
    return [
      q,
      ...current.where((e) => e.toLowerCase() != q.toLowerCase()),
    ].take(maxSearchHistory).toList();
  }

  /// Ghi [query] vào đầu lịch sử (bỏ trùng, giới hạn [maxSearchHistory]).
  Future<void> addSearchHistory(String query) async {
    await _sp.setStringList(
      _kSearchHistory,
      mergeSearchHistory(
        _sp.getStringList(_kSearchHistory) ?? const [],
        query,
      ),
    );
  }

  Future<void> clearSearchHistory() => _sp.remove(_kSearchHistory);

  // ----- Nguồn truyện -----

  NovelSource get source => SourceRegistry.byId(_sp.getString(_kSource));

  Future<void> saveSource(NovelSource s) => _sp.setString(_kSource, s.id);

  // ----- Bộ lọc trang chủ -----

  StoryFilter get filter => StoryFilter(
    status:
        _enumByName(StatusFilter.values, _sp.getString(_kStatus)) ??
        StatusFilter.all,
    sex: _enumByName(SexFilter.values, _sp.getString(_kSex)) ?? SexFilter.all,
    sort:
        _enumByName(SortOption.values, _sp.getString(_kSort)) ??
        SortOption.latest,
    category: _category(),
  );

  Future<void> saveFilter(StoryFilter f) async {
    await _sp.setString(_kStatus, f.status.name);
    await _sp.setString(_kSex, f.sex.name);
    await _sp.setString(_kSort, f.sort.name);
    await _sp.setString(_kCategoryId, f.category.id);
    await _sp.setString(_kCategoryName, f.category.name);
  }

  Category _category() {
    final id = _sp.getString(_kCategoryId) ?? '';
    if (id.isEmpty) return kAllCategories;
    return Category(
      id: id,
      name: _sp.getString(_kCategoryName) ?? 'Thể loại',
      slug: '',
    );
  }

  // ----- Cỡ chữ / nền / font trình đọc -----

  ReaderSettings get readerSettings => ReaderSettings(
    fontSize: (_sp.getDouble(_kFontSize) ?? 26).clamp(
      kReaderFontMin,
      kReaderFontMax,
    ),
    lineHeight: (_sp.getDouble(_kLineHeight) ?? kReaderLineHeightMin).clamp(
      kReaderLineHeightMin,
      kReaderLineHeightMax,
    ),
    themeId: () {
      final saved = _sp.getString(_kThemeId);
      if (saved != null) return saved;
      // Người dùng mới (không có cả khoá mới lẫn khoá cũ) -> nền sepia.
      // Người dùng cũ vẫn dùng _legacyThemeId() để không bị đổi nền dưới chân.
      return _sp.containsKey(_kLegacyThemeIndex)
          ? _legacyThemeId()
          : 'sepia';
    }(),
    fontId: _sp.getString(_kFontId) ?? kDefaultReaderFont.id,
  );

  Future<void> saveReaderSettings(ReaderSettings s) async {
    await _sp.setDouble(_kFontSize, s.fontSize);
    await _sp.setDouble(_kLineHeight, s.lineHeight);
    await _sp.setString(_kThemeId, s.themeId);
    await _sp.setString(_kFontId, s.fontId);
  }

  /// Bản cũ lưu nền theo chỉ số của bảng 3 tông (Sáng / Vàng / Tối) — dịch
  /// sang id để người đang đọc dở không bị đổi nền dưới chân.
  String _legacyThemeId() {
    const byIndex = ['light', 'sepia', 'dark'];
    final i = _sp.getInt(_kLegacyThemeIndex) ?? 0;
    return i >= 0 && i < byIndex.length ? byIndex[i] : byIndex.first;
  }

  // ----- Tự tải truyện ra EPUB -----

  EpubSettings get epubSettings => EpubSettings(
    enabled: _sp.getBool(_kEpubEnabled) ?? EpubSettings.defaultEnabled,
    // Chỉ macOS mới cho chọn thư mục tuỳ ý; iOS luôn dùng thư mục sandbox hiện
    // tại của app (bỏ qua path đã lưu — có thể là path Mac/container cũ đã lệch).
    path: Platform.isMacOS
        ? (_sp.getString(_kEpubPath) ?? EpubSettings.defaultPath)
        : EpubSettings.defaultPath,
  );

  Future<void> saveEpubSettings(EpubSettings s) async {
    await _sp.setBool(_kEpubEnabled, s.enabled);
    await _sp.setString(_kEpubPath, s.path);
  }

  // ----- Chỗ đọc dở trong chương -----

  late final ReadingProgressStore progress = ReadingProgressStore(_sp);

  // ----- Danh sách "Đang đọc" cục bộ (nguồn không đồng bộ máy chủ) -----

  late final LocalReadingsStore localReadings = LocalReadingsStore(_sp);

  // ----- Phiên đăng nhập (tách riêng theo từng nguồn truyện) -----
  //
  // Mỗi nguồn là một tài khoản khác nhau (Firebase vs Sanctum vs ...). Dùng
  // chung một chỗ lưu thì đổi nguồn qua lại sẽ ghi đè/xoá phiên của nguồn kia.
  // Khoá gồm `NovelSource.id` -> id **không được đổi** sau khi phát hành.

  String _key(String base, NovelSource s) => '${base}_${s.id}';

  Session? session(NovelSource b) {
    final token = _sp.getString(_key(_kToken, b));
    final refresh = _sp.getString(_key(_kRefreshToken, b));
    final uid = _sp.getString(_key(_kUserId, b));
    if (token == null || refresh == null || uid == null) return null;
    return Session(token: token, refreshToken: refresh, userId: uid);
  }

  Future<void> saveSession(NovelSource b, Session s) async {
    await _sp.setString(_key(_kToken, b), s.token);
    await _sp.setString(_key(_kRefreshToken, b), s.refreshToken);
    await _sp.setString(_key(_kUserId, b), s.userId);
  }

  Future<void> clearSession(NovelSource b) async {
    await _sp.remove(_key(_kToken, b));
    await _sp.remove(_key(_kRefreshToken, b));
    await _sp.remove(_key(_kUserId, b));
  }

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    if (name == null) return null;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}
