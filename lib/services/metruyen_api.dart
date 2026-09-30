import 'dart:async';

import 'package:flutter/foundation.dart' show ValueChanged, ValueListenable;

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
import 'sync/sync_service.dart';

export 'api_types.dart';
export 'source/novel_source.dart';
export 'source/source_capabilities.dart';
export 'source/source_registry.dart';

/// Facade nguồn truyện: giữ nguồn đang chọn và chuyển tiếp mọi lời gọi tới
/// [NovelBackend] của nó. Toàn bộ UI chỉ nói chuyện với lớp này.
class MeTruyenApi {
  MeTruyenApi({
    NovelSource? source,
    LocalReadingsStore? localReadings,
    this.syncPageGap = const Duration(milliseconds: 250),
  }) : _source = source ?? SourceRegistry.fallback,
       // ignore: prefer_initializing_formals — tên tham số public khác tên field private
       _localReadings = localReadings {
    _impl = _build(_source);
  }

  NovelSource _source;
  late NovelBackend _impl;

  /// Nghỉ giữa hai trang khi kéo tủ truyện ([syncReadings]): tủ cả nghìn bộ là
  /// cả trăm request liền, dồn dập quá thì máy chủ chặn giữa chừng. Test đặt 0.
  final Duration syncPageGap;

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
    _chapterContentCache.clear();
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

  /// Chủ động làm mới token trước khi nó chết, thay vì đợi ăn 401 giữa chừng.
  /// `false` = nguồn này không gia hạn được — chỉ còn nước đăng nhập lại.
  Future<bool> refreshSession() => _impl.refreshExpiredToken();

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
  final Map<String, Map<String, _Entry<List<ChapterNavItem>>>>
  _chapterListCache = {};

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
    final bySource = _pruneSource(_detailCache, _source.id);
    final hit = bySource?[id];
    if (hit != null && hit.fresh) return hit.value;
    final story = await _impl.fetchStoryDetail(id);
    (_detailCache[_source.id] ??= {})[id] = _Entry(
      story,
      DateTime.now().add(_detailTtl),
    );
    return story;
  }

  /// Danh sách thể loại, có đệm ngắn theo nguồn — Home dựng lại (mở app, đổi
  /// tab, đổi filter) là có sẵn ngay, không tốn một mạng-gọi mỗi lần.
  Future<List<Category>> fetchCategories() async {
    _pruneSingle(_categoriesCache);
    final hit = _categoriesCache[_source.id];
    if (hit != null && hit.fresh) return hit.value;
    final list = await _impl.fetchCategories();
    _categoriesCache[_source.id] = _Entry(
      list,
      DateTime.now().add(_categoriesTtl),
    );
    return list;
  }

  Future<List<Story>> fetchStoriesByAuthor(String authorId, {int page = 1}) =>
      _related(
        'author:$authorId:$page',
        () => _impl.fetchStoriesByAuthor(authorId, page: page),
      );

  Future<List<Story>> fetchStoriesByUploader(
    String uploaderId, {
    int page = 1,
  }) => _related(
    'uploader:$uploaderId:$page',
    () => _impl.fetchStoriesByUploader(uploaderId, page: page),
  );

  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) {
    // Chỉ cache trang-1 (phần xem trước mục lục): page sau là load-more, giữ
    // thẳng để khỏi phình đệm và không giữ data cũ lâu.
    if (page != 1) return _impl.fetchChapters(bookId, page: page);
    final bySource = _pruneSource(_chaptersP1Cache, _source.id);
    final hit = bySource?[bookId];
    if (hit != null && hit.fresh) return Future.value(hit.value);
    return _impl.fetchChapters(bookId, page: 1).then((list) {
      if (list.isNotEmpty) {
        (_chaptersP1Cache[_source.id] ??= {})[bookId] = _Entry(
          list,
          DateTime.now().add(_chaptersP1Ttl),
        );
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
    final bySource = _pruneSource(_relatedCache, _source.id);
    final hit = bySource?[key];
    if (hit != null && hit.fresh) return hit.value;
    final list = await load();
    if (list.isNotEmpty) {
      (_relatedCache[_source.id] ??= {})[key] = _Entry(
        list,
        DateTime.now().add(_relatedTtl),
      );
    }
    return list;
  }

  /// Danh sách chương cho mục lục, có bộ nhớ đệm ngắn hạn — mở lại reader cùng
  /// truyện trong phiên là có ngay, không gọi lại mạng. Nguồn không có mục lục
  /// trả [const []] (có đệm cũng chẳng giúp), nên chỉ giữ khi có dữ liệu.
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final bySource = _pruneSource(_chapterListCache, _source.id);
    final hit = bySource?[bookId];
    if (hit != null && hit.fresh) return hit.value;
    final nav = await _impl.fetchChapterSelectList(bookId);
    if (nav.isNotEmpty) {
      (_chapterListCache[_source.id] ??= {})[bookId] = _Entry(
        nav,
        DateTime.now().add(_chapterListTtl),
      );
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
    final bySource = _pruneSource(_chapterContentCache, _source.id);
    final hit = bySource?[id];
    if (hit != null && hit.fresh) return Future.value(hit.value);
    return _impl.fetchChapterContent(id).then((content) {
      (_chapterContentCache[_source.id] ??= {})[id] = _Entry(
        content,
        DateTime.now().add(_chapterContentTtl),
      );
      return content;
    });
  }

  /// Xoá lười các entry hết hạn trong một map cache lồng (theo nguồn) để khỏi
  /// phình RAM qua phiên dài — mỗi lần đọc một nguồn chỉ quét đúng map nguồn đó.
  static Map<String, _Entry<T>>? _pruneSource<T>(
    Map<String, Map<String, _Entry<T>>> cache,
    String sourceId,
  ) {
    final bySource = cache[sourceId];
    if (bySource == null) return null;
    final now = DateTime.now();
    bySource.removeWhere((_, e) => !now.isBefore(e.expires));
    if (bySource.isEmpty) cache.remove(sourceId);
    return bySource;
  }

  /// Xoá lười entry hết hạn cho cache phẳng (danh sách thể loại theo nguồn).
  static void _pruneSingle<T>(Map<String, _Entry<T>> cache) {
    final now = DateTime.now();
    cache.removeWhere((_, e) => !now.isBefore(e.expires));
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
    // Hẹn đẩy lên Firestore cho các máy khác. Gọi vô điều kiện — chưa bật đồng
    // bộ thì đây là no-op, còn bật rồi thì phải chạy kể cả với nguồn không có
    // máy chủ riêng (đó mới đúng là nơi cần đồng bộ nhất).
    SyncService.instance.schedule();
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

  void _trackReadingThrottled(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) {
    final key = (bookId, chapterId);
    if (_lastServerRead == key) return; // đã đẩy chương này gần đây
    _serverReadCooldown?.cancel();
    _lastServerRead = key;
    _serverReadCooldown = Timer(_serverReadCooldownDur, () {
      _lastServerRead = null; // hết cooldown -> chương mới có thể đẩy tiếp
    });
    unawaited(
      _impl.trackReading(bookId, chapterId, chapterIndex).catchError((_) {}),
    );
  }

  /// Có đẩy tiến độ lên máy chủ được không — nguồn phải hỗ trợ **và** phải đang
  /// đăng nhập. Thiếu vế nào thì bản cục bộ là nguồn sự thật duy nhất.
  bool get _syncsToServer => can.readingSync && isAuthenticated;

  /// Chốt an toàn cho vòng đồng bộ — **không** phải hạn mức tủ truyện: vòng
  /// dừng khi hết trang hoặc API bắt đầu trả lặp. 1000 trang × 15 = 15.000 bộ.
  static const _syncPageCap = 1000;

  /// Đồng bộ danh sách đọc của nguồn đang chọn từ máy chủ (thiết bị khác) vào
  /// kho cục bộ chung, để cập nhật danh sách "Đang đọc". Trộn theo `updatedAt`
  /// — luôn giữ bản mới nhất giữa máy chủ và cục bộ. Trộn từng trang một, nên
  /// đứt giữa chừng thì phần đã kéo về vẫn còn.
  ///
  /// Trả về số truyện đã kéo về; báo tiến độ qua [onProgress]. **Ném**
  /// [ApiException] khi lỗi — trước đây nuốt lỗi, và một trang hỏng trông y
  /// hệt "hết danh sách": tủ 788 bộ chỉ về ~20 bộ mà không ai hay.
  Future<int> syncReadings({ValueChanged<int>? onProgress}) async {
    final store = _localReadings;
    if (!_syncsToServer || store == null) return 0;
    // Chốt nguồn lúc bắt đầu: vòng này chạy nền cả phút, người dùng đổi nguồn
    // giữa chừng thì truyện không được ghi nhầm sang nguồn mới.
    final source = _source;
    final impl = _impl;
    final seen = <String>{};
    for (var page = 1; page <= _syncPageCap; page++) {
      if (page > 1) await Future<void>.delayed(syncPageGap);
      final list = await impl.fetchReadings(page: page);
      final fresh = list.where((r) => seen.add(r.bookId)).toList();
      // Trang rỗng = hết; trang toàn truyện đã thấy = API trả lặp, cũng dừng.
      if (fresh.isEmpty) break;
      await store.merge(source, fresh);
      onProgress?.call(seen.length);
    }
    return seen.length;
  }

  /// Danh sách "Đang đọc" — đọc từ kho cục bộ chung nên gom được mọi nguồn,
  /// không phụ thuộc tài khoản hay nguồn đang chọn. Trả trọn trong một trang;
  /// trang sau rỗng để vòng tải dừng.
  Future<List<Reading>> fetchReadings({int page = 1}) => Future.value(
    page <= 1
        ? (_localReadings?.all() ?? const <Reading>[])
        : const <Reading>[],
  );

  /// Tiến độ đọc của [bookId] (thuộc nguồn đang chọn) — đọc từ kho cục bộ, là
  /// nguồn sự thật cho mọi nguồn sau khi đã đồng bộ khi đăng nhập.
  Future<Reading?> fetchBookProgress(String bookId) async =>
      _localReadings?.progress(_source, bookId);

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
