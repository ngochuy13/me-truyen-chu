import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../../source/source_http.dart';
import 'truyenfull_mapper.dart';
import 'truyenfull_parser.dart';
import 'truyenfull_site.dart';

/// Hai site **cùng mã nguồn "truyenfull"**, khác nhau đúng phần đường dẫn nên
/// dùng chung backend + parser, mỗi site chỉ khai một [TruyenFullSite].
/// Xem `docs/nguon-truyenfull.md`.

/// Nguồn `truyenhoan.com` — kế nhiệm `truyenfull.tv`.
const NovelSource kTruyenHoanSource = NovelSource(
  id: 'truyenhoan', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Hoàn',
  host: 'truyenhoan.com',
  description: 'Truyện full tiếng Việt',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    register: false,
    ranking: false, // "Truyện Hot" đã dùng làm kiểu sắp xếp, không có BXH thật
    // Trang thể loại của site **chỉ có truyện hoàn** nên lọc trạng thái sẽ mâu
    // thuẫn với lọc thể loại -> tắt hẳn thay vì để nút nói dối.
    statusFilter: false,
    readingSync: false, // không có tài khoản -> "Đang đọc" lưu cục bộ
  ),
  build: _buildTruyenHoan,
);

/// Nguồn `truyenfull.live` — kho lớn nhất còn sống của dòng truyenfull.
const NovelSource kTruyenFullSource = NovelSource(
  id: 'truyenfull', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Full',
  host: 'truyenfull.live',
  description: 'Truyện full tiếng Việt',
  capabilities: SourceCapabilities(
    // Site không có trang "mới đăng" riêng.
    sorts: [SortOption.latest, SortOption.mostRead],
    register: false,
    ranking: false,
    // Có `/the-loai/{x}/hoan/` (hoàn thành) nhưng **không** có trang "đang ra"
    // -> bật lọc trạng thái là hứa suông một nửa.
    statusFilter: false,
    readingSync: false,
  ),
  build: _buildTruyenFull,
);

/// Nguồn `truyenfull.win` — clone cùng mã nguồn truyenfull.
const NovelSource kTruyenFullWinSource = NovelSource(
  id: 'truyenfullwin', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Full Win',
  host: 'truyenfull.win',
  description: 'Truyện full tiếng Việt',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.mostRead],
    register: false,
    ranking: false,
    statusFilter: false,
    readingSync: false,
  ),
  build: _buildTruyenFullWin,
);

NovelBackend _buildTruyenHoan() => TruyenFullBackend(site: kTruyenHoanSite);
NovelBackend _buildTruyenFull() => TruyenFullBackend(site: kTruyenFullSite);
NovelBackend _buildTruyenFullWin() =>
    TruyenFullBackend(site: kTruyenFullWinSite);

/// Client cho site truyenfull. [unwrap] trả **HTML thô**, mỗi hàm tự cào phần
/// mình cần qua [TruyenFullParser] rồi mới đưa qua mapper.
class TruyenFullBackend extends NovelBackend with SourceHttp {
  TruyenFullBackend({required TruyenFullSite site, http.Client? client})
    : _site = site,
      _parse = TruyenFullParser(site),
      httpClient = client ?? http.Client();

  final TruyenFullSite _site;
  final TruyenFullParser _parse;
  final TruyenFullMapper _map = const TruyenFullMapper();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => _site.baseUrl.replaceFirst('https://', '');

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml',
    // Trang chặn client không giống trình duyệt.
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
  };

  /// Trả HTML thô. Bắt buộc decode UTF-8 từ `bodyBytes` — `res.body` đoán sai
  /// bảng mã là vỡ hết dấu tiếng Việt.
  @override
  Future<dynamic> unwrap(http.Response res) async {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  // ---------------------------------------------------------------- Truyện

  /// Chọn thể loại thì đi trang thể loại, không thì trang danh sách theo kiểu
  /// sắp xếp. Phân trang là **đoạn đường dẫn** `/trang-{n}/`, không phải query
  /// — `?page=` bị làm ngơ (vẫn trả trang 1).
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final category = filter.category.id;
    final base = category.isNotEmpty
        ? _site.genrePath(category)
        : _site.listPath(filter.sort);
    return _stories(_paged(base, page));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories('tim-kiem/', {
      'tukhoa': q,
      if (page > 1) _site.searchPageParam: page,
    });
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get('$id/', const {}) as String;
    final data = _parse.story(html, id: id);
    if (data.isEmpty) throw const ApiException('Không tìm thấy truyện này.');
    return _map.story(data);
  }

  /// Dải "Cùng tác giả" — site có sẵn trang `/tac-gia/{slug}/`.
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    return _stories('tac-gia/$authorId/');
  }

  /// Menu "Thể loại" nằm trong trang chủ — cào ra thay vì hardcode, site thêm
  /// bớt mục là app tự theo.
  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get('', const {}) as String;
    return _map.categories(_parse.categories(html));
  }

  Future<List<Story>> _stories(
    String path, [
    Map<String, dynamic> query = const {},
  ]) async {
    final html = await get(path, query) as String;
    return _map.stories(_parse.stories(html));
  }

  static String _paged(String base, int page) =>
      page <= 1 ? '$base/' : '$base/trang-$page/';

  // --------------------------------------------------------------- Chương

  /// Trang truyện liệt kê 20–50 chương mỗi trang (tuỳ site), phân trang cùng
  /// kiểu danh sách.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(_paged(bookId, page), const {}) as String;
    return _map.chapters(_parse.chapters(html));
  }

  /// Không có endpoint trả trọn danh sách chương; tải hết mọi trang chỉ để mở
  /// modal nhảy chương là quá tốn -> để trình đọc tự lùi về `next`/`previous`.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get('$id${_site.chapterSuffix}', const {}) as String;
    final data = _parse.chapterContent(html, id: id);
    if ((data['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Site đọc chay: không đăng nhập, không lưu tiến độ. Cờ trong
  // `SourceCapabilities` đã ẩn hết mấy màn này, nên phần dưới chỉ là hợp đồng.

  static const _kNoAccount = ApiException(
    'Nguồn này không có tài khoản — đọc trực tiếp thôi.',
  );

  @override
  Future<void> login(String email, String password) async => throw _kNoAccount;

  @override
  Future<void> register(String email, String password) async =>
      throw _kNoAccount;

  @override
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) {}

  @override
  Future<AppUser> fetchAccount() async => throw _kNoAccount;

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) async {}

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async => const [];

  @override
  Future<Reading?> fetchBookProgress(String bookId) async => null;

  @override
  void dispose() => httpClient.close();
}
