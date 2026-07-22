import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'api_types.dart';
import 'backends/lono_backend.dart';
import 'backends/metruyenchu_backend.dart';
import 'novel_backend.dart';

export 'api_types.dart';

/// Facade nguồn truyện: chọn backend lúc chạy, chuyển tiếp mọi lời gọi tới
/// [NovelBackend] đang chọn. Giữ nguyên bề mặt cũ để các trang không phải sửa.
class MeTruyenApi {
  MeTruyenApi({Backend backend = Backend.metruyenchu}) : _backend = backend {
    _impl = _create(backend);
  }

  Backend _backend;
  late NovelBackend _impl;

  /// Gọi khi đổi backend -> lớp UI dựng lại danh sách theo nguồn mới.
  void Function()? onBackendChanged;

  void Function(String token, String refreshToken, String userId)?
      _onSessionRefreshed;

  Backend get backend => _backend;

  NovelBackend _create(Backend b) {
    final impl = switch (b) {
      Backend.metruyenchu => MetruyenchuBackend(),
      Backend.lono => LonoBackend(),
    };
    impl.onSessionRefreshed = _onSessionRefreshed;
    return impl;
  }

  /// Đổi backend: giải phóng cái cũ, tạo cái mới, xoá phiên (auth khác nhau).
  void switchBackend(Backend b) {
    if (b == _backend) return;
    _impl.dispose();
    _backend = b;
    _impl = _create(b);
    onBackendChanged?.call();
  }

  // ----- Trạng thái đăng nhập (uỷ quyền cho backend hiện tại) -----

  String? get authToken => _impl.authToken;
  set authToken(String? v) => _impl.authToken = v;

  String? get refreshToken => _impl.refreshToken;
  set refreshToken(String? v) => _impl.refreshToken = v;

  String? get userId => _impl.userId;
  set userId(String? v) => _impl.userId = v;

  bool get isAuthenticated => _impl.isAuthenticated;
  bool get supportsRegister => _impl.supportsRegister;
  bool get supportsGenderFilter => _impl.supportsGenderFilter;

  set onSessionRefreshed(
      void Function(String token, String refreshToken, String userId)? cb) {
    _onSessionRefreshed = cb;
    _impl.onSessionRefreshed = cb;
  }

  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) =>
      _impl.restoreSession(
          token: token, refreshToken: refreshToken, userId: userId);

  // ----- Chuyển tiếp API -----

  Future<List<Story>> fetchStories({required StoryFilter filter, int page = 1}) =>
      _impl.fetchStories(filter: filter, page: page);

  Future<List<Story>> searchStories(String keyword, {int page = 1}) =>
      _impl.searchStories(keyword, page: page);

  Future<List<Story>> fetchRanking({required LeaderboardType type, int page = 1}) =>
      _impl.fetchRanking(type: type, page: page);

  Future<Story> fetchStoryDetail(String id) => _impl.fetchStoryDetail(id);

  Future<List<Category>> fetchCategories() => _impl.fetchCategories();

  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) =>
      _impl.fetchChapters(bookId, page: page);

  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) =>
      _impl.fetchChapterSelectList(bookId);

  Future<ChapterContent> fetchChapterContent(String id) =>
      _impl.fetchChapterContent(id);

  Future<void> login(String email, String password) =>
      _impl.login(email, password);

  Future<void> register(String email, String password) =>
      _impl.register(email, password);

  Future<AppUser> fetchAccount() => _impl.fetchAccount();

  Future<void> trackReading(String bookId, String chapterId, int chapterIndex) =>
      _impl.trackReading(bookId, chapterId, chapterIndex);

  Future<List<Reading>> fetchReadings({int page = 1}) =>
      _impl.fetchReadings(page: page);

  Future<Reading?> fetchBookProgress(String bookId) =>
      _impl.fetchBookProgress(bookId);

  void dispose() => _impl.dispose();
}
