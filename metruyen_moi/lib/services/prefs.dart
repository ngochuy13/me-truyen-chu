import 'package:shared_preferences/shared_preferences.dart';

import 'metruyen_api.dart';

/// Lưu/đọc tuỳ chọn người dùng (bộ lọc, cỡ chữ) qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kSort = 'filter_sort';
  static const _kStatus = 'filter_status';
  static const _kSex = 'filter_sex';
  static const _kChapters = 'filter_chapters';
  static const _kGenre = 'filter_genre';
  static const _kType = 'filter_type';
  static const _kFontSize = 'reader_font_size';
  static const _kReaderTheme = 'reader_theme';
  static const _kToken = 'auth_token';
  static const _kUserId = 'auth_user_id';

  static Future<Prefs> load() async {
    return Prefs._(await SharedPreferences.getInstance());
  }

  // ----- Bộ lọc trang chủ -----

  StoryFilter get filter => StoryFilter(
        sort: _enumByName(SortOption.values, _sp.getString(_kSort)) ??
            SortOption.newest,
        status: _enumByName(StatusFilter.values, _sp.getString(_kStatus)) ??
            StatusFilter.all,
        sex: _enumByName(SexFilter.values, _sp.getString(_kSex)) ??
            SexFilter.all,
        chapters: _enumByName(ChapterFilter.values, _sp.getString(_kChapters)) ??
            ChapterFilter.all,
        genre: _genreById(_sp.getInt(_kGenre)),
        type: _enumByName(TypeFilter.values, _sp.getString(_kType)) ??
            TypeFilter.picked,
      );

  Future<void> saveFilter(StoryFilter f) async {
    await _sp.setString(_kSort, f.sort.name);
    await _sp.setString(_kStatus, f.status.name);
    await _sp.setString(_kSex, f.sex.name);
    await _sp.setString(_kChapters, f.chapters.name);
    await _sp.setInt(_kGenre, f.genre.id);
    await _sp.setString(_kType, f.type.name);
  }

  static Genre _genreById(int? id) {
    if (id == null) return kAllGenres;
    for (final g in kGenres) {
      if (g.id == id) return g;
    }
    return kAllGenres;
  }

  // ----- Cỡ chữ trình đọc -----

  double get fontSize => _sp.getDouble(_kFontSize) ?? 19;

  Future<void> saveFontSize(double v) => _sp.setDouble(_kFontSize, v);

  int get readerTheme => _sp.getInt(_kReaderTheme) ?? 0;

  Future<void> saveReaderTheme(int v) => _sp.setInt(_kReaderTheme, v);

  // ----- Phiên đăng nhập -----

  String? get token => _sp.getString(_kToken);
  int? get userId => _sp.getInt(_kUserId);

  Future<void> saveSession(String token, int userId) async {
    await _sp.setString(_kToken, token);
    await _sp.setInt(_kUserId, userId);
  }

  Future<void> clearSession() async {
    await _sp.remove(_kToken);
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
