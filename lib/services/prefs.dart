import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/category.dart';
import '../models/epub_settings.dart';
import '../theme/reader/reader_settings.dart';
import 'api_types.dart';
import 'bookmarks.dart';
import 'content_filter.dart';
import 'json.dart';
import 'local_readings.dart';
import 'reading_progress.dart';
import 'source/novel_source.dart';
import 'source/source_registry.dart';
import 'sync/sync_store.dart';

/// Lưu/đọc tuỳ chọn người dùng (bộ lọc, cỡ chữ, phiên) qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp, this._secure, this._secureTokens);

  final SharedPreferences _sp;

  /// Kho bí mật cho cookie phiên của nguồn đăng nhập trên web — không để
  /// plaintext trong SharedPreferences (xem [saveSession]).
  final FlutterSecureStorage _secure;

  /// Bộ nhớ đệm cookie phiên vừa đọc từ [_secure] — giữ [session] đồng bộ.
  final Map<String, String> _secureTokens;

  static const _kStatus = 'filter_status';
  static const _kSex = 'filter_sex';
  static const _kSort = 'filter_sort';
  static const _kCategoryId = 'filter_category_id';
  static const _kCategoryName = 'filter_category_name';
  static const _kHomeSource = 'filter_source';
  static const _kFontSize = 'reader_font_size';
  static const _kLineHeight = 'reader_line_height';
  static const _kThemeId = 'reader_theme_id';
  static const _kFontId = 'reader_font_id';
  static const _kLegacyThemeIndex = 'reader_theme'; // bản cũ lưu theo chỉ số
  // Các tuỳ chọn trình đọc đến sau (lề, giãn đoạn, độ sáng, tự cuộn...) gộp
  // chung một khoá JSON — bốn khoá trên giữ nguyên cho bản app cũ đọc được.
  static const _kReaderExtra = 'reader_settings_extra';
  static const _kToken = 'auth_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kUserId = 'auth_user_id';
  static const _kLoginEmail = 'auth_login_email';
  static const _kSource = 'backend'; // giữ khoá cũ để không mất lựa chọn
  static const _kEpubEnabled = 'epub_auto_download';
  static const _kEpubPath = 'epub_download_path';
  static const _kEpubUpdateCheckedAt = 'epub_update_checked_at';
  static const _kSearchHistory = 'search_history';
  static const _kHiddenSources = 'hidden_sources';
  static const _kHiddenSourcesAt = 'hidden_sources_at';
  // Khoá mới và cũ của danh sách "Đang đọc" cục bộ (để di chuyển dữ liệu cũ).
  static const _kLocalReadings = 'local_readings';
  static const _kLegacyReadingsPrefix = 'local_readings_';

  /// Chạy trong `flutter test`: không có Keychain/Keystore thật, mà gọi vào là
  /// method channel không bao giờ trả -> treo test. Bỏ qua kho bí mật.
  static bool get _testEnv => Platform.environment['FLUTTER_TEST'] == 'true';

  static Future<String?> _secureRead(
    FlutterSecureStorage secure,
    String key,
  ) async {
    if (_testEnv) return null;
    try {
      return await secure.read(key: key);
    } catch (e) {
      debugPrint('Không đọc được cookie phiên: $e');
      return null;
    }
  }

  static Future<bool> _secureRun(
    FlutterSecureStorage secure,
    Future<void> Function() op,
  ) async {
    if (_testEnv) return false;
    try {
      await op();
      return true;
    } catch (e) {
      debugPrint('Không dùng được secure storage: $e');
      return false;
    }
  }

  static Future<Prefs> load() async {
    final sp = await SharedPreferences.getInstance();
    await _migrateLocalReadings(sp);
    const secure = FlutterSecureStorage(
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
    );
    final tokens = <String, String>{};
    // Chỉ nguồn có đăng nhập web mới cần kho bí mật; đọc vào bộ nhớ để
    // [session] đọc đồng bộ. Lỗi nền tảng (chưa có Keychain/Keystore) thì bỏ.
    for (final s in SourceRegistry.all) {
      if (s.webLogin == null) continue;
      final v = await _secureRead(secure, _secureKey(s));
      if (v != null && v.isNotEmpty) tokens[s.id] = v;
    }
    return Prefs._(sp, secure, tokens);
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
      mergeSearchHistory(_sp.getStringList(_kSearchHistory) ?? const [], query),
    );
  }

  Future<void> clearSearchHistory() => _sp.remove(_kSearchHistory);

  // ----- Nguồn truyện -----

  NovelSource get source => SourceRegistry.byId(_sp.getString(_kSource));

  Future<void> saveSource(NovelSource s) => _sp.setString(_kSource, s.id);

  /// Id các nguồn người dùng đã giấu khỏi danh sách chọn nguồn.
  ///
  /// Nguồn là site ngoài: có site chết hẳn, có site đổi tên miền rồi không bao
  /// giờ trả dữ liệu nữa. Bỏ hẳn khỏi registry thì người khác mất nguồn còn
  /// sống, nên chỉ **giấu khỏi danh sách của máy này** — và luôn hiện lại được.
  Set<String> get hiddenSources =>
      (_sp.getStringList(_kHiddenSources) ?? const []).toSet();

  /// Báo mỗi lần tập nguồn đang bật thay đổi (bấm công tắc, hoặc một vòng đồng
  /// bộ nền kéo về trạng thái từ máy khác).
  ///
  /// Cần thiết vì `RootShell` giữ các tab trong `IndexedStack`: tắt một nguồn ở
  /// tab "Nguồn" **không** dựng lại trang chủ, nên nếu trang chủ không nghe ai
  /// cả thì nó cứ gom đúng tập nguồn nó chụp lúc mở, cho tới khi khởi động lại
  /// app — người dùng bấm tắt xong thấy truyện của nguồn đó vẫn nằm nguyên đó.
  final ValueNotifier<int> activeSourcesRevision = ValueNotifier(0);

  /// Các nguồn **đang bật** — cả registry trừ nguồn đã ẩn.
  ///
  /// Đây là phạm vi trang chủ và tìm kiếm gom dữ liệu: ẩn một nguồn nghĩa là
  /// "đừng lấy truyện ở đây nữa", không chỉ là dọn cho danh sách chọn nguồn
  /// gọn mắt. Nguồn đang đăng nhập luôn có mặt (nó không ẩn được, xem
  /// [setSourceHidden]) nên danh sách không bao giờ rỗng.
  List<NovelSource> get activeSources {
    final hidden = hiddenSources;
    return [
      for (final s in SourceRegistry.all)
        if (!hidden.contains(s.id)) s,
    ];
  }

  /// Giấu / hiện lại một nguồn.
  ///
  /// Nguồn **đang dùng** không giấu được: giấu xong thì màn chọn nguồn trỏ vào
  /// một dòng không còn ở đó, và người dùng hết đường đổi lại. Trả về `false`
  /// khi không có gì đổi (đã ở đúng trạng thái đó, hoặc bị chặn).
  Future<bool> setSourceHidden(String id, bool hidden) async {
    if (hidden && id == source.id) return false;
    final next = hiddenSources;
    if (hidden ? !next.add(id) : !next.remove(id)) return false;
    final stamps = hiddenSourcesAt;
    // Dấu phải **luôn tiến**: bấm ẩn rồi bấm hiện lại trong cùng một mili-giây
    // (hoặc đồng hồ máy chạy lùi) mà hai dấu bằng nhau thì luật hoà "ẩn thắng"
    // sẽ nuốt mất lượt hiện lại.
    final now = DateTime.now().millisecondsSinceEpoch;
    final prev = stamps[id] ?? 0;
    await _writeHidden(next, {...stamps, id: now > prev ? now : prev + 1});
    return true;
  }

  /// Lần cuối **máy này** đổi trạng thái giấu của từng nguồn (millis).
  ///
  /// Ghi cả lượt *hiện lại* chứ không chỉ lượt giấu: không có dấu cho lượt hiện
  /// lại thì máy kia (vẫn đang giấu nguồn đó) sẽ giấu lại ở vòng đồng bộ sau, và
  /// người dùng không bao giờ bỏ giấu được.
  Map<String, int> get hiddenSourcesAt {
    final raw = _sp.getString(_kHiddenSourcesAt);
    if (raw == null || raw.isEmpty) return const {};
    final Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      return const {}; // prefs hỏng -> coi như chưa có dấu, đừng làm sập app
    }
    if (parsed is! Map) return const {};
    return {
      for (final e in parsed.entries)
        if (Json.integer(e.value) > 0) '${e.key}': Json.integer(e.value),
    };
  }

  Future<void> _writeHidden(Set<String> ids, Map<String, int> stamps) async {
    await _sp.setStringList(_kHiddenSources, ids.toList()..sort());
    // Chỉ giữ dấu của id còn nghĩa lý: id đang giấu, hoặc id từng giấu rồi hiện
    // lại (bia mộ — thứ giữ cho lượt hiện lại thắng máy kia).
    final kept = {
      for (final id in (stamps.keys.toList()..sort()))
        if (stamps[id]! > 0) id: stamps[id]!,
    };
    await _sp.setString(_kHiddenSourcesAt, jsonEncode(kept));
    // Mọi đường ghi (bấm công tắc lẫn trộn từ đồng bộ) đều đi qua đây, nên đây
    // là chỗ duy nhất phải bắn tín hiệu.
    activeSourcesRevision.value++;
  }

  /// Trộn danh sách nguồn đã giấu từ một gói `settings` (file sao lưu hoặc bản
  /// kéo về từ đồng bộ) vào máy này. Trả về **số nguồn đổi trạng thái**.
  ///
  /// Trộn theo dấu thời gian **từng id**, không phải cả danh sách: hai máy giấu
  /// hai nguồn khác nhau thì giữ cả hai, còn giấu/hiện cùng một nguồn thì bên
  /// ra tay sau thắng. Hoà (cả hai cùng chưa có dấu — gói của bản app cũ) thì
  /// *giấu* thắng: bên kia biết site đã chết, máy này chỉ là chưa nghe tin.
  Future<int> mergeHiddenSources(JsonMap settings) async {
    final remoteIds = settings['hiddenSources'];
    if (remoteIds is! List) return 0;
    final remote = remoteIds
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final rawAt = settings['hiddenSourcesAt'];
    final remoteAt = <String, int>{
      if (rawAt is Map)
        for (final e in rawAt.entries)
          if (Json.integer(e.value) > 0) '${e.key}': Json.integer(e.value),
    };

    final local = hiddenSources;
    final localAt = hiddenSourcesAt;
    final ids = {...local, ...remote, ...localAt.keys, ...remoteAt.keys};

    final merged = <String>{};
    final mergedAt = <String, int>{};
    var changed = 0;
    for (final id in ids) {
      final lAt = localAt[id] ?? 0;
      final rAt = remoteAt[id] ?? 0;
      final lHidden = local.contains(id);
      final rHidden = remote.contains(id);
      final takeRemote = rAt > lAt || (rAt == lAt && rHidden);
      final hidden = takeRemote ? rHidden : lHidden;
      if (hidden) merged.add(id);
      final at = takeRemote ? rAt : lAt;
      if (at > 0) mergedAt[id] = at;
      if (hidden != lHidden) changed++;
    }
    if (changed == 0 && mergedAt.length == localAt.length) return 0;
    await _writeHidden(merged, mergedAt);
    return changed;
  }

  /// Các nguồn hiện ra ở màn chọn nguồn.
  ///
  /// Nguồn đang dùng luôn có mặt kể cả khi nằm trong danh sách giấu — file sao
  /// lưu từ máy khác có thể giấu đúng nguồn máy này đang chạy.
  List<NovelSource> get visibleSources {
    final hidden = hiddenSources;
    final current = source;
    return [
      for (final s in SourceRegistry.all)
        if (s.id == current.id || !hidden.contains(s.id)) s,
    ];
  }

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

  /// Nguồn duy nhất trang chủ đang lọc theo; rỗng = gom mọi nguồn đang bật.
  ///
  /// Tách khỏi [filter] vì [StoryFilter] đi thẳng xuống từng nguồn, còn "chỉ
  /// nguồn nào" là chuyện của lớp gom — nguồn không cần biết.
  String get homeSourceId => _sp.getString(_kHomeSource) ?? '';

  Future<void> saveHomeSourceId(String id) => _sp.setString(_kHomeSource, id);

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

  ReaderSettings get readerSettings {
    final base = ReaderSettings(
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
        return _sp.containsKey(_kLegacyThemeIndex) ? _legacyThemeId() : 'sepia';
      }(),
      fontId: _sp.getString(_kFontId) ?? kDefaultReaderFont.id,
    );
    final extra = _jsonMap(_sp.getString(_kReaderExtra));
    return extra == null
        ? base
        : ReaderSettings.fromJson(extra, fallback: base);
  }

  Future<void> saveReaderSettings(ReaderSettings s) async {
    await _sp.setDouble(_kFontSize, s.fontSize);
    await _sp.setDouble(_kLineHeight, s.lineHeight);
    await _sp.setString(_kThemeId, s.themeId);
    await _sp.setString(_kFontId, s.fontId);
    await _sp.setString(_kReaderExtra, jsonEncode(s.toJson()));
  }

  /// Giải một chuỗi JSON object; hỏng hoặc không phải object thì `null` —
  /// prefs hỏng không được làm sập trình đọc.
  static Map<String, Object?>? _jsonMap(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map ? Map<String, Object?>.from(v) : null;
    } on FormatException {
      return null;
    }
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
    // Chỉ iOS mới bỏ qua path đã lưu: app sống trong sandbox nên đường dẫn cũ
    // là của container đã bị hệ điều hành dời chỗ. Mọi nền tảng còn lại đều
    // cho chọn thư mục tuỳ ý, phải đọc lại lựa chọn của người dùng — trước đây
    // điều kiện viết là `isMacOS` nên Windows/Linux/Android lưu xong vẫn rơi
    // về thư mục mặc định ở lần mở app sau.
    path: Platform.isIOS
        ? EpubSettings.defaultPath
        : (_sp.getString(_kEpubPath) ?? EpubSettings.defaultPath),
  );

  Future<void> saveEpubSettings(EpubSettings s) async {
    await _sp.setBool(_kEpubEnabled, s.enabled);
    await _sp.setString(_kEpubPath, s.path);
  }

  /// Lần cuối dò chương mới cho các truyện đã tải đủ (xem `EpubAutoResume`).
  DateTime? get epubUpdateCheckedAt {
    final ms = _sp.getInt(_kEpubUpdateCheckedAt);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveEpubUpdateCheckedAt(DateTime at) =>
      _sp.setInt(_kEpubUpdateCheckedAt, at.millisecondsSinceEpoch);

  // ----- Chỗ đọc dở trong chương -----

  late final ReadingProgressStore progress = ReadingProgressStore(_sp);

  // ----- Danh sách "Đang đọc" cục bộ (nguồn không đồng bộ máy chủ) -----

  late final LocalReadingsStore localReadings = LocalReadingsStore(_sp);

  // ----- Dấu trang & bộ lọc nội dung của trình đọc -----

  late final BookmarkStore bookmarks = BookmarkStore(_sp);

  late final ContentRuleStore contentRules = ContentRuleStore(_sp);

  // ----- Đồng bộ nhiều máy -----
  //
  // Chỉ giữ *trạng thái* đồng bộ (mã, phiên, lần chạy cuối). Dữ liệu đem đồng
  // bộ vẫn là hai kho ở trên, gói lại bởi `BackupService`.

  late final SyncStore sync = SyncStore(_sp);

  // ----- Phiên đăng nhập (tách riêng theo từng nguồn truyện) -----
  //
  // Mỗi nguồn là một tài khoản khác nhau (Firebase vs Sanctum vs ...). Dùng
  // chung một chỗ lưu thì đổi nguồn qua lại sẽ ghi đè/xoá phiên của nguồn kia.
  // Khoá gồm `NovelSource.id` -> id **không được đổi** sau khi phát hành.

  String _key(String base, NovelSource s) => '${base}_${s.id}';

  static String _secureKey(NovelSource s) => 'web_session_${s.id}';

  /// Token phiên của [b]: nguồn đăng nhập web thì lấy kho bí mật, không thì
  /// lấy SharedPreferences. Vẫn đọc lại prefs làm chỗ dựa cho phiên cũ (bản
  /// trước khi khoá token nằm secure) — ghi mới thì luôn đi secure.
  String? _token(NovelSource b) {
    if (b.webLogin != null) {
      final secure = _secureTokens[b.id];
      if (secure != null) return secure;
    }
    return _sp.getString(_key(_kToken, b));
  }

  Session? session(NovelSource b) {
    final token = _token(b);
    final refresh = _sp.getString(_key(_kRefreshToken, b));
    final uid = _sp.getString(_key(_kUserId, b));
    if (token == null || refresh == null || uid == null) return null;
    return Session(token: token, refreshToken: refresh, userId: uid);
  }

  Future<void> saveSession(NovelSource b, Session s) async {
    await _sp.setString(_key(_kRefreshToken, b), s.refreshToken);
    await _sp.setString(_key(_kUserId, b), s.userId);
    if (b.webLogin == null) {
      await _sp.setString(_key(_kToken, b), s.token);
      return;
    }
    // Cookie phiên là bí mật đăng nhập — đưa sang secure storage. Không lùi
    // về plaintext khi lỗi: mất phiên chỉ phải đăng nhập lại, hơn lộ cookie.
    if (await _secureRun(
      _secure,
      () => _secure.write(key: _secureKey(b), value: s.token),
    )) {
      _secureTokens[b.id] = s.token;
    }
  }

  Future<void> clearSession(NovelSource b) async {
    if (b.webLogin != null) {
      _secureTokens.remove(b.id);
      await _secureRun(_secure, () => _secure.delete(key: _secureKey(b)));
    }
    await _sp.remove(_key(_kToken, b));
    await _sp.remove(_key(_kRefreshToken, b));
    await _sp.remove(_key(_kUserId, b));
  }

  /// Email đã dùng để đăng nhập nguồn này, giữ lại **qua cả đăng xuất và hết
  /// hạn phiên** để điền sẵn ô Email cho lần sau.
  ///
  /// Chỉ email, không có mật khẩu: mật khẩu để Keychain (iOS) / Autofill
  /// (Android) giữ — chúng có mã hoá theo thiết bị, SharedPreferences thì không.
  String? loginEmail(NovelSource b) => _sp.getString(_key(_kLoginEmail, b));

  Future<void> saveLoginEmail(NovelSource b, String email) async =>
      _sp.setString(_key(_kLoginEmail, b), email);

  // ----- Sao lưu / khôi phục tuỳ chọn -----

  /// Ảnh chụp các tuỳ chọn để đưa vào file sao lưu.
  ///
  /// **Không** gồm phiên đăng nhập (token/refresh/userId): file sao lưu hay
  /// được bưng qua Zalo, Drive, USB — lộ token là mất tài khoản. Cũng không
  /// gồm đường dẫn thư mục EPUB: máy khác thì path khác, chép sang chỉ tổ trỏ
  /// vào chỗ không tồn tại.
  Map<String, dynamic> exportSettings() {
    final r = readerSettings;
    final f = filter;
    return {
      'source': source.id,
      'reader': r.toJson(),
      'contentRules': contentRules.export(),
      'filter': {
        'status': f.status.name,
        'sex': f.sex.name,
        'sort': f.sort.name,
        'categoryId': f.category.id,
        'categoryName': f.category.name,
      },
      'epub': {'enabled': epubSettings.enabled},
      'searchHistory': searchHistory,
      'hiddenSources': hiddenSources.toList()..sort(),
      'hiddenSourcesAt': hiddenSourcesAt,
    };
  }

  /// Ghi đè tuỳ chọn bằng bản trong file sao lưu. Khoá nào thiếu thì giữ
  /// nguyên giá trị đang có — file của bản app cũ vẫn dùng được.
  ///
  /// Chỉ chạm đĩa: bản đang nằm trong bộ nhớ của các màn hình không tự đổi
  /// theo, nên nơi gọi phải bảo người dùng khởi động lại app.
  Future<void> restoreSettings(Map<String, dynamic> data) async {
    final reader = data['reader'];
    if (reader is Map) {
      await saveReaderSettings(
        ReaderSettings.fromJson(
          Map<String, Object?>.from(reader),
          fallback: readerSettings,
        ),
      );
    }

    await contentRules.restore(data['contentRules']);

    final f = data['filter'];
    if (f is Map) {
      final now = filter;
      final categoryId = Json.text(f['categoryId']);
      await saveFilter(
        StoryFilter(
          status:
              _enumByName(StatusFilter.values, f['status']?.toString()) ??
              now.status,
          sex: _enumByName(SexFilter.values, f['sex']?.toString()) ?? now.sex,
          sort:
              _enumByName(SortOption.values, f['sort']?.toString()) ?? now.sort,
          category: categoryId.isEmpty
              ? kAllCategories
              : Category(
                  id: categoryId,
                  name: Json.text(f['categoryName'], or: 'Thể loại'),
                  slug: '',
                ),
        ),
      );
    }

    final epub = data['epub'];
    if (epub is Map && epub.containsKey('enabled')) {
      // Path giữ nguyên của máy này — chỉ nhận cờ bật/tắt.
      await saveEpubSettings(
        epubSettings.copyWith(enabled: Json.flag(epub['enabled'])),
      );
    }

    final history = data['searchHistory'];
    if (history is List) {
      await _sp.setStringList(
        _kSearchHistory,
        history
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(maxSearchHistory)
            .toList(),
      );
    }

    final hidden = data['hiddenSources'];
    if (hidden is List) {
      final ids = hidden
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      // Đây là nhánh **đè** (người dùng bấm "phục hồi cài đặt"): lấy nguyên
      // danh sách trong file, kèm dấu thời gian của file để vòng đồng bộ sau
      // không lôi lại thứ vừa bị đè.
      final rawAt = data['hiddenSourcesAt'];
      final now = DateTime.now().millisecondsSinceEpoch;
      await _writeHidden(ids, {
        for (final id in {...ids, ...hiddenSourcesAt.keys})
          id: rawAt is Map && Json.integer(rawAt[id]) > 0
              ? Json.integer(rawAt[id])
              : now,
      });
    }

    // Nguồn để cuối: đổi nguồn là thứ nặng đô nhất, các phần trên đã ghi xong.
    final restored = SourceRegistry.find(Json.text(data['source']));
    if (restored != null) await saveSource(restored);
  }

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    if (name == null) return null;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}
