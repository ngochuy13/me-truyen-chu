import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'api_types.dart';
import 'novel_backend.dart';
import 'source/novel_source.dart';
import 'source/source_capabilities.dart';
import 'source/source_registry.dart';

export 'api_types.dart';
export 'source/novel_source.dart';
export 'source/source_capabilities.dart';
export 'source/source_registry.dart';

/// Facade nguồn truyện: giữ nguồn đang chọn và chuyển tiếp mọi lời gọi tới
/// [NovelBackend] của nó. Toàn bộ UI chỉ nói chuyện với lớp này.
class MeTruyenApi {
  MeTruyenApi({NovelSource? source})
    : _source = source ?? SourceRegistry.fallback {
    _impl = _build(_source);
  }

  NovelSource _source;
  late NovelBackend _impl;

  /// Gọi khi đổi nguồn -> lớp UI dựng lại danh sách theo nguồn mới.
  void Function()? onSourceChanged;

  void Function(String token, String refreshToken, String userId)?
  _onSessionRefreshed;

  NovelSource get source => _source;

  /// Nguồn hiện tại làm được những gì — UI ẩn/hiện điều khiển theo đây.
  SourceCapabilities get can => _source.capabilities;

  NovelBackend _build(NovelSource s) {
    final impl = s.build();
    impl.onSessionRefreshed = _onSessionRefreshed;
    return impl;
  }

  /// Đổi nguồn: giải phóng client cũ, dựng client mới. Phiên đăng nhập của mỗi
  /// nguồn được lưu riêng nên đổi qua lại không mất đăng nhập.
  void switchSource(NovelSource s) {
    if (s == _source) return;
    _impl.dispose();
    _source = s;
    _impl = _build(s);
    onSourceChanged?.call();
  }

  // ----- Trạng thái đăng nhập (uỷ quyền cho backend hiện tại) -----

  String? get authToken => _impl.authToken;
  set authToken(String? v) => _impl.authToken = v;

  String? get refreshToken => _impl.refreshToken;
  set refreshToken(String? v) => _impl.refreshToken = v;

  String? get userId => _impl.userId;
  set userId(String? v) => _impl.userId = v;

  bool get isAuthenticated => _impl.isAuthenticated;

  set onSessionRefreshed(
    void Function(String token, String refreshToken, String userId)? cb,
  ) {
    _onSessionRefreshed = cb;
    _impl.onSessionRefreshed = cb;
  }

  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) => _impl.restoreSession(
    token: token,
    refreshToken: refreshToken,
    userId: userId,
  );

  // ----- Chuyển tiếp API -----

  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) => _impl.fetchStories(filter: filter, page: page);

  Future<List<Story>> searchStories(String keyword, {int page = 1}) =>
      _impl.searchStories(keyword, page: page);

  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) => _impl.fetchRanking(type: type, page: page);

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

  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) => _impl.trackReading(bookId, chapterId, chapterIndex);

  Future<List<Reading>> fetchReadings({int page = 1}) =>
      _impl.fetchReadings(page: page);

  Future<Reading?> fetchBookProgress(String bookId) =>
      _impl.fetchBookProgress(bookId);

  void dispose() => _impl.dispose();
}
