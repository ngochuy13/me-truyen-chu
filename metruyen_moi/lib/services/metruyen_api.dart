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

  /// Bộ nhớ đệm ngắn hạn cho trang chi tiết truyện: mở đi mở lại cùng một
  /// truyện trong phiên (kể cả lướt từ trang này sang trang kia) thì không phải
  /// gọi lại mạng. Giữ theo nguồn để đổi nguồn không dính dữ liệu cũ của nguồn
  /// khác. TTL ngắn nên dữ liệu vẫn đủ tươi, không lo chương mới bị giữ quá lâu.
  final Map<String, Map<String, _DetailEntry>> _detailCache = {};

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
    _detailCache.clear(); // dữ liệu cũ thuộc nguồn khác — bỏ kẻo lẫn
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

  /// Thời gian coi trang chi tiết là còn tươi trước khi gọi lại mạng.
  static const _detailTtl = Duration(minutes: 5);

  /// Lấy chi tiết một truyện, có bộ nhớ đệm ngắn hạn theo nguồn — mở lại cùng
  /// truyện trong phiên là có ngay, không tốn một mạng-gọi nữa. Hết TTL thì gọi
  /// lại nền để lấy bản mới.
  Future<Story> fetchStoryDetail(String id) async {
    final bySource = _detailCache[_source.id];
    final hit = bySource?[id];
    if (hit != null && hit.fresh) return hit.story;
    final story = await _impl.fetchStoryDetail(id);
    (_detailCache[_source.id] ??= {})[id] = _DetailEntry(
      story: story,
      expires: DateTime.now().add(_detailTtl),
    );
    return story;
  }

  Future<List<Category>> fetchCategories() => _impl.fetchCategories();

  Future<List<Story>> fetchStoriesByAuthor(String authorId) =>
      _impl.fetchStoriesByAuthor(authorId);

  Future<List<Story>> fetchStoriesByUploader(String uploaderId) =>
      _impl.fetchStoriesByUploader(uploaderId);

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

  /// Ghi nhận vừa đọc một chương: **luôn** lưu bản cục bộ, rồi mới đẩy lên máy
  /// chủ nếu nguồn có đồng bộ và đang có phiên đăng nhập.
  ///
  /// Trước đây hai đường này loại trừ nhau theo [SourceCapabilities.readingSync]
  /// — mà thứ quyết định bản ghi có tới nơi hay không lại là [isAuthenticated]:
  /// nguồn đồng bộ + chưa đăng nhập thì `trackReading` lặng lẽ no-op, còn nhánh
  /// cục bộ đã bị bỏ qua, nên khách đọc bao nhiêu cũng mất sạch. Đọc offline từ
  /// epub cũng hỏng y vậy vì lời gọi mạng không đi được.
  ///
  /// Nhận cả [Story] (không chỉ id) để bản ghi cục bộ có đủ tên + ảnh bìa mà
  /// render thẻ, khỏi gọi mạng lại.
  Future<void> recordReading(
    Story book,
    String chapterId,
    int chapterIndex,
  ) async {
    await _localReadings?.record(
      _source,
      book: book,
      chapterId: chapterId,
      chapterIndex: chapterIndex,
    );
    if (!_syncsToServer) return;
    await _impl.trackReading(book.id, chapterId, chapterIndex);
  }

  /// Có đẩy tiến độ lên máy chủ được không — nguồn phải hỗ trợ **và** phải đang
  /// đăng nhập. Thiếu vế nào thì bản cục bộ là nguồn sự thật duy nhất.
  bool get _syncsToServer => can.readingSync && isAuthenticated;

  Future<List<Reading>> fetchReadings({int page = 1}) {
    if (_syncsToServer) return _impl.fetchReadings(page: page);
    // Cục bộ trả trọn trong một trang -> trang sau rỗng để vòng tải dừng.
    return Future.value(
      page <= 1 ? (_localReadings?.list(_source) ?? const []) : const [],
    );
  }

  /// Máy chủ là nguồn ưu tiên (đồng bộ giữa nhiều máy), bản cục bộ đỡ phía sau
  /// cho lúc chưa đăng nhập hoặc chương vừa đọc chưa kịp lên server.
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (_syncsToServer) {
      final remote = await _impl.fetchBookProgress(bookId);
      if (remote != null) return remote;
    }
    return _localReadings?.progress(_source, bookId);
  }

  void dispose() => _impl.dispose();
}

/// Một mục trong bộ nhớ đệm chi tiết truyện — giữ dữ liệu + thời điểm hết hạn.
class _DetailEntry {
  final Story story;
  final DateTime expires;
  const _DetailEntry({required this.story, required this.expires});

  bool get fresh => DateTime.now().isBefore(expires);
}
