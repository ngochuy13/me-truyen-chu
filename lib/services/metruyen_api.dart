import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;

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
  final Map<String, Map<String, _Entry<Story>>> _detailCache = {};

  /// Gọi khi đổi nguồn -> lớp UI dựng lại danh sách theo nguồn mới.
  void Function()? onSourceChanged;

  void Function(String token, String refreshToken, String userId)?
  _onSessionRefreshed;

  NovelSource get source => _source;

  /// Nguồn hiện tại làm được những gì — UI ẩn/hiện điều khiển theo đây.
  SourceCapabilities get can => _source.capabilities;

  /// Nguồn hiện tại còn sống không (mất khi request gọi hết host dự phòng
  /// vẫn không về được). UI dùng để cảnh báo "nguồn đang lỗi" thay vì
  /// fallback câm lặng. Đổi nguồn là backend mới build lại -> cờ tự về `true`.
  ValueListenable<bool> get sourceHealthy => _impl.healthy;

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
    _chapterListCache.clear();
    _relatedCache.clear();
    _chaptersP1Cache.clear();
    _categoriesCache.clear();
    _readingsP1Cache.clear();
    _chapterContentCache.clear();
    _bookProgressCache.clear();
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

  /// Thời gian coi danh sách chương là còn tươi trước khi gọi lại mạng —
  /// mở reader cùng truyện thì không tốn một mạng-gọi cho select-list nữa.
  static const _chapterListTtl = Duration(minutes: 10);

  /// Thời gian coi danh sách thể loại là còn tươi. Thể loại rất hiếm đổi nên
  /// TTL dài hơn các thứ khác, chỉ cần không giữ vĩnh viễn là đủ.
  static const _categoriesTtl = Duration(hours: 1);

  /// TTL cho dải "Cùng tác giả / Cùng đăng bởi": dữ liệu tĩnh trong một phiên
  /// (kho truyện nhà xuất bản không đổi mỗi giây) — mở đi mở lại trang chi tiết
  /// cùng tác giả thì khỏi gọi lại mạng, rút thời gian xuất hiện của dải.
  static const _relatedTtl = Duration(minutes: 5);

  /// TTL cho trang-1 danh sách chương (phần xem trước trên trang chi tiết).
  /// Mở lại cùng truyện trong phiên là có ngay mục lục preview, không gọi mạng.
  /// Chỉ cache page 1 — các trang load-more sau vẫn đi thẳng, không phình đệm.
  static const _chaptersP1Ttl = Duration(minutes: 10);

  /// Bộ nhớ đệm danh sách chương (chapter-select) theo nguồn + truyện, TTL ngắn
  /// như dòng [fetchStoryDetail]. Chương mới thường ra theo ngày nên TTL này đủ
  /// an toàn, mà mở đi mở lại reader thì khỏi gọi mạng lần nào.
  final Map<String, Map<String, _Entry<List<ChapterNavItem>>>> _chapterListCache = {};

  /// Bộ nhớ đệm dải related ("Cùng tác giả", "Cùng đăng bởi") theo nguồn. Key
  /// bọc tên loại (`author:`/`uploader:`) vì hai loại đó có thể trùng id, đổi
  /// nguồn thì cache mới. TTL ngắn — kho truyện thay đổi theo ngày, đủ an toàn.
  final Map<String, Map<String, _Entry<List<Story>>>> _relatedCache = {};

  /// Bộ nhớ đệm trang-1 danh sách chương (preview trên trang chi tiết) theo
  /// nguồn + truyện.
  final Map<String, Map<String, _Entry<List<Chapter>>>> _chaptersP1Cache = {};

  /// Bộ nhớ đệm danh sách thể loại theo nguồn. Thể loại thay đổi hiếm (nguồn
  /// thêm/bớt lúc hiếm), nên mỗi lần nguồn & Home dựng lại (mở app, đổi tab)
  /// đều có sẵn mà khỏi gọi mạng — HomeTab initState gọi cái này mỗi lần tạo.
  final Map<String, _Entry<List<Category>>> _categoriesCache = {};

  /// Lấy chi tiết một truyện, có bộ nhớ đệm ngắn hạn theo nguồn — mở lại cùng
  /// truyện trong phiên là có ngay, không tốn một mạng-gọi nữa. Hết TTL thì gọi
  /// lại nền để lấy bản mới.
  Future<Story> fetchStoryDetail(String id) async {
    final bySource = _detailCache[_source.id];
    final hit = bySource?[id];
    if (hit != null && hit.fresh) return hit.value;
    final story = await _impl.fetchStoryDetail(id);
    (_detailCache[_source.id] ??= {})[id] =
        _Entry(story, DateTime.now().add(_detailTtl));
    return story;
  }

  /// Danh sách thể loại, có đệm ngắn theo nguồn — Home dựng lại (mở app, đổi
  /// tab, đổi filter) là có sẵn ngay, không tốn một mạng-gọi mỗi lần.
  Future<List<Category>> fetchCategories() async {
    final hit = _categoriesCache[_source.id];
    if (hit != null && hit.fresh) return hit.value;
    final list = await _impl.fetchCategories();
    _categoriesCache[_source.id] = _Entry(list, DateTime.now().add(_categoriesTtl));
    return list;
  }

  Future<List<Story>> fetchStoriesByAuthor(String authorId) =>
      _related('author:$authorId', () => _impl.fetchStoriesByAuthor(authorId));

  Future<List<Story>> fetchStoriesByUploader(String uploaderId) =>
      _related('uploader:$uploaderId', () => _impl.fetchStoriesByUploader(uploaderId));

  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) {
    // Chỉ cache trang-1 (phần xem trước mục lục): page sau là load-more, giữ
    // thẳng để khỏi phình đệm và không giữ data cũ lâu.
    if (page != 1) return _impl.fetchChapters(bookId, page: page);
    final bySource = _chaptersP1Cache[_source.id];
    final hit = bySource?[bookId];
    if (hit != null && hit.fresh) return Future.value(hit.value);
    return _impl.fetchChapters(bookId, page: 1).then((list) {
      if (list.isNotEmpty) {
        (_chaptersP1Cache[_source.id] ??= {})[bookId] =
            _Entry(list, DateTime.now().add(_chaptersP1Ttl));
      }
      return list;
    });
  }

  /// Bọc tải dải related bằng cache ngắn hạn theo nguồn. Key đã có tiền tố loại
  /// (`author:`/`uploader:`) để không trùng nhau; chỉ giữ khi có dữ liệu.
  Future<List<Story>> _related(
    String key,
    Future<List<Story>> Function() load,
  ) async {
    final bySource = _relatedCache[_source.id];
    final hit = bySource?[key];
    if (hit != null && hit.fresh) return hit.value;
    final list = await load();
    if (list.isNotEmpty) {
      (_relatedCache[_source.id] ??= {})[key] =
          _Entry(list, DateTime.now().add(_relatedTtl));
    }
    return list;
  }

  /// Danh sách chương cho mục lục, có bộ nhớ đệm ngắn hạn — mở lại reader cùng
  /// truyện trong phiên là có ngay, không gọi lại mạng. Nguồn không có mục lục
  /// trả [const []] (có đệm cũng chẳng giúp), nên chỉ giữ khi có dữ liệu.
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final bySource = _chapterListCache[_source.id];
    final hit = bySource?[bookId];
    if (hit != null && hit.fresh) return hit.value;
    final nav = await _impl.fetchChapterSelectList(bookId);
    if (nav.isNotEmpty) {
      (_chapterListCache[_source.id] ??= {})[bookId] =
          _Entry(nav, DateTime.now().add(_chapterListTtl));
    }
    return nav;
  }

  /// TTL cho nội dung chương: nội dung gần như bất biến sau khi đăng, và reader
  /// đọc đi đọc lại / đổi chương / mở lại đúng chương là chuyện thường. Cache
  /// trong phiên giúp bỏ một round-trip mạng mỗi lần mở trùng.
  static const _chapterContentTtl = Duration(minutes: 10);

  /// Bộ nhớ đệm nội dung chương theo nguồn + id chương.
  final Map<String, Map<String, _Entry<ChapterContent>>> _chapterContentCache =
      {};

  Future<ChapterContent> fetchChapterContent(String id) {
    final hit = _chapterContentCache[_source.id]?[id];
    if (hit != null && hit.fresh) return Future.value(hit.value);
    return _impl.fetchChapterContent(id).then((content) {
      (_chapterContentCache[_source.id] ??= {})[id] =
          _Entry(content, DateTime.now().add(_chapterContentTtl));
      return content;
    });
  }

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
    // Đẩy lên máy chủ thì gom lại: qua prefetch/đổi chương nhanh, nhiều cuộc
    // gọi mạng trùng chương xảy ra ngay sát nhau. Throttle để mỗi chương chỉ
    // lên máy chủ một lần / khoảng thời gian, tiến độ cục bộ vẫn ghi ngay.
    _trackReadingThrottled(book.id, chapterId, chapterIndex);
  }

  /// Bản ghi trước đó (bookId, chapterId) để bỏ qua cuộc gọi lặp.
  (String, String)? _lastServerRead;
  Timer? _serverReadCooldown;
  static const _serverReadCooldownDur = Duration(seconds: 30);

  void _trackReadingThrottled(String bookId, String chapterId, int chapterIndex) {
    final key = (bookId, chapterId);
    if (_lastServerRead == key) return; // đã đẩy chương này gần đây
    _serverReadCooldown?.cancel();
    _lastServerRead = key;
    _serverReadCooldown = Timer(_serverReadCooldownDur, () {
      _lastServerRead = null; // hết cooldown -> chương mới có thể đẩy tiếp
    });
    unawaited(_impl.trackReading(bookId, chapterId, chapterIndex).catchError((_) {}));
  }

  /// Có đẩy tiến độ lên máy chủ được không — nguồn phải hỗ trợ **và** phải đang
  /// đăng nhập. Thiếu vế nào thì bản cục bộ là nguồn sự thật duy nhất.
  bool get _syncsToServer => can.readingSync && isAuthenticated;

  /// TTL cho trang-1 "Đang đọc" (phía máy chủ) — người dùng vào lại tab Đang đọc
  /// rất thường xuyên trong một phiên, và tác vụ ghi tiến độ đã gom về cooldown
  /// 30s nên dữ liệu 30s cũ là đủ tươi. Chỉ cache trang 1 — trang sau xuống dốc
  /// là load-more, giữ thẳng khỏi phình đệm.
  static const _readingsP1Ttl = Duration(seconds: 30);

  /// Cache trang-1 "Đang đọc" theo nguồn để vào lại tab này khỏi gọi mạng thừa.
  final Map<String, _Entry<List<Reading>>> _readingsP1Cache = {};

  Future<List<Reading>> fetchReadings({int page = 1}) {
    if (_syncsToServer) {
      // Chỉ cache trang-1 (vòng tải); page sau giữ thẳng.
      if (page == 1) {
        final hit = _readingsP1Cache[_source.id];
        if (hit != null && hit.fresh) return Future.value(hit.value);
        return _impl.fetchReadings(page: 1).then((list) {
          if (list.isNotEmpty) {
            _readingsP1Cache[_source.id] =
                _Entry(list, DateTime.now().add(_readingsP1Ttl));
          }
          return list;
        });
      }
      return _impl.fetchReadings(page: page);
    }
    // Cục bộ trả trọn trong một trang -> trang sau rỗng để vòng tải dừng.
    return Future.value(
      page <= 1 ? (_localReadings?.list(_source) ?? const []) : const [],
    );
  }

  /// Máy chủ là nguồn ưu tiên (đồng bộ giữa nhiều máy), bản cục bộ đỡ phía sau
  /// cho lúc chưa đăng nhập hoặc chương vừa đọc chưa kịp lên server.
  /// Cache theo nguồn + truyện trong phiên: mở đi mở lại trang chi tiết / reader
  /// của cùng một truyện thì khỏi gọi lại mạng cho tiến độ đọc. TTL ngắn để vẫn
  /// nhận bản mới sau khi đọc tiếp chương không quá lâu.
  static const _bookProgressTtl = Duration(seconds: 30);

  /// Bộ nhớ đệm tiến độ đọc một truyện (theo nguồn + bookId).
  final Map<String, Map<String, _Entry<Reading?>>> _bookProgressCache = {};

  Future<Reading?> fetchBookProgress(String bookId) async {
    final bySource = _bookProgressCache[_source.id];
    final hit = bySource?[bookId];
    if (hit != null && hit.fresh) return hit.value;
    if (_syncsToServer) {
      final remote = await _impl.fetchBookProgress(bookId);
      (_bookProgressCache[_source.id] ??= {})[bookId] = _Entry(
        remote,
        DateTime.now().add(_bookProgressTtl),
      );
      if (remote != null) return remote;
    }
    final local = _localReadings?.progress(_source, bookId);
    (_bookProgressCache[_source.id] ??= {})[bookId] = _Entry(
      local,
      DateTime.now().add(_bookProgressTtl),
    );
    return local;
  }

  void dispose() {
    _serverReadCooldown?.cancel();
    _impl.dispose();
  }
}

/// Một mục trong bộ nhớ đệm TTL — giữ dữ liệu + thời điểm hết hạn. Dùng chung
/// cho cache chi tiết truyện và danh sách chương.
class _Entry<T> {
  final T value;
  final DateTime expires;
  const _Entry(this.value, this.expires);

  bool get fresh => DateTime.now().isBefore(expires);
}
