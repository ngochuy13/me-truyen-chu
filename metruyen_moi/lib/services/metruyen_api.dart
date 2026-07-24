import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'api_types.dart';
import 'local_readings.dart';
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
  MeTruyenApi({NovelSource? source, LocalReadingsStore? localReadings})
    : _source = source ?? SourceRegistry.fallback,
      // ignore: prefer_initializing_formals — tên tham số public khác tên field private
      _localReadings = localReadings {
    _impl = _build(_source);
  }

  NovelSource _source;
  late NovelBackend _impl;

  /// Lịch sử đọc cục bộ — dùng cho nguồn không đồng bộ máy chủ. `null` trong
  /// vài test không cần tới "Đang đọc".
  final LocalReadingsStore? _localReadings;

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

  /// Ghi nhận vừa đọc một chương. Nguồn đồng bộ máy chủ -> đẩy lên server;
  /// nguồn không đồng bộ -> lưu vào danh sách "Đang đọc" cục bộ, nhờ đó tab
  /// "Đang đọc" của mọi nguồn hoạt động như nhau.
  ///
  /// Nhận cả [Story] (không chỉ id) để bản ghi cục bộ có đủ tên + ảnh bìa mà
  /// render thẻ, khỏi gọi mạng lại.
  Future<void> recordReading(Story book, String chapterId, int chapterIndex) {
    if (can.readingSync) {
      return _impl.trackReading(book.id, chapterId, chapterIndex);
    }
    return _localReadings?.record(
          _source,
          book: book,
          chapterId: chapterId,
          chapterIndex: chapterIndex,
        ) ??
        Future.value();
  }

  Future<List<Reading>> fetchReadings({int page = 1}) {
    if (can.readingSync) return _impl.fetchReadings(page: page);
    // Cục bộ trả trọn trong một trang -> trang sau rỗng để vòng tải dừng.
    return Future.value(
      page <= 1 ? (_localReadings?.list(_source) ?? const []) : const [],
    );
  }

  Future<Reading?> fetchBookProgress(String bookId) {
    if (can.readingSync) return _impl.fetchBookProgress(bookId);
    return Future.value(_localReadings?.progress(_source, bookId));
  }

  void dispose() => _impl.dispose();
}
