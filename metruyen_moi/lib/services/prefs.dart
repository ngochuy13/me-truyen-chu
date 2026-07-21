import 'package:shared_preferences/shared_preferences.dart';

import '../models/category.dart';
import 'api_types.dart';

/// Lưu/đọc tuỳ chọn người dùng (bộ lọc, cỡ chữ, phiên) qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kStatus = 'filter_status';
  static const _kSex = 'filter_sex';
  static const _kCategoryId = 'filter_category_id';
  static const _kCategoryName = 'filter_category_name';
  static const _kFontSize = 'reader_font_size';
  static const _kReaderTheme = 'reader_theme';
  static const _kToken = 'auth_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kUserId = 'auth_user_id';
  static const _kBackend = 'backend';

  static Future<Prefs> load() async {
    return Prefs._(await SharedPreferences.getInstance());
  }

  // ----- Backend nguồn truyện -----

  Backend get backend =>
      Backend.values.firstWhere((b) => b.name == _sp.getString(_kBackend),
          orElse: () => Backend.metruyenchu);

  Future<void> saveBackend(Backend b) => _sp.setString(_kBackend, b.name);

  // ----- Bộ lọc trang chủ -----

  StoryFilter get filter => StoryFilter(
        status: _enumByName(StatusFilter.values, _sp.getString(_kStatus)) ??
            StatusFilter.all,
        sex: _enumByName(SexFilter.values, _sp.getString(_kSex)) ??
            SexFilter.all,
        category: _category(),
      );

  Future<void> saveFilter(StoryFilter f) async {
    await _sp.setString(_kStatus, f.status.name);
    await _sp.setString(_kSex, f.sex.name);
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

  // ----- Cỡ chữ / nền trình đọc -----

  double get fontSize => _sp.getDouble(_kFontSize) ?? 19;
  Future<void> saveFontSize(double v) => _sp.setDouble(_kFontSize, v);

  int get readerTheme => _sp.getInt(_kReaderTheme) ?? 0;
  Future<void> saveReaderTheme(int v) => _sp.setInt(_kReaderTheme, v);

  // ----- Phiên đăng nhập -----

  String? get token => _sp.getString(_kToken);
  String? get refreshToken => _sp.getString(_kRefreshToken);
  String? get userId => _sp.getString(_kUserId);

  Future<void> saveSession(
      String token, String refreshToken, String userId) async {
    await _sp.setString(_kToken, token);
    await _sp.setString(_kRefreshToken, refreshToken);
    await _sp.setString(_kUserId, userId);
  }

  Future<void> clearSession() async {
    await _sp.remove(_kToken);
    await _sp.remove(_kRefreshToken);
    await _sp.remove(_kUserId);
  }

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    if (name == null) return null;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}
