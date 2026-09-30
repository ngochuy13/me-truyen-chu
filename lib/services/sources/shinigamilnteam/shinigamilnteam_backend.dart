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
import 'shinigamilnteam_catalog.dart';
import 'shinigamilnteam_mapper.dart';
import 'shinigamilnteam_parser.dart';
import 'shinigamilnteam_site.dart';

/// Nguồn **Shinigami Light Novel Team** (`shinigamilnteam.com`) — nhóm dịch
/// light novel tự dựng site, render server, tự cào HTML. Trang chi tiết chứa
/// **toàn bộ** danh sách chương (chia theo tập, không phân trang chương).
const NovelSource kShinigamiLnSource = NovelSource(
  id: 'shinigamilnteam', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Shinigami LN',
  host: 'shinigamilnteam.com',
  description: 'Light novel dịch Việt của nhóm Shinigami',
  capabilities: SourceCapabilities(
    // Lướt = `/tieu-thuyet`; thể loại `/the-loai/{Tên}`; tình trạng
    // `/tinh-trang/{Tên}` (đang ra / hoàn thành). Tìm kiếm lọc tại máy trên
    // cả danh mục (site dùng Google CSE). Không xếp hạng, không tài khoản.
    sorts: [SortOption.latest],
    categoryFilter: true,
    statusFilter: true,
    ranking: false,
    register: false,
    readingSync: false,
  ),
  build: _buildShinigamiLn,
);

NovelBackend _buildShinigamiLn() => ShinigamiLnBackend(site: kShinigamiLnSite);

/// Client `shinigamilnteam.com` — [unwrap] trả HTML thô, parser bóc ra.
class ShinigamiLnBackend extends NovelBackend with SourceHttp {
  ShinigamiLnBackend({required this.site, http.Client? client})
    : _map = ShinigamiLnMapper(site: site),
      httpClient = client ?? http.Client();

  final ShinigamiLnSite site;
  final ShinigamiLnParser _parse = const ShinigamiLnParser();
  final ShinigamiLnMapper _map;
  late final ShinigamiLnCatalog _catalog = ShinigamiLnCatalog(_page);

  /// Id truyện -> danh sách chương đã tải. Trang đọc không ghi số thứ tự
  /// chương nên tra ở đây (khỏi tải lại trang chi tiết mỗi lần lật chương).
  final Map<String, List<Chapter>> _chapterLists = {};

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'ShinigamiLN';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
  };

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

  /// Thể loại thắng tình trạng khi chọn cả hai (site không lọc kép được).
  /// Trang thể loại / tình trạng lẫn truyện tranh -> lọc bỏ; một trang toàn
  /// truyện tranh sẽ ra rỗng và danh sách dừng sớm (hiếm, chấp nhận).
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final base = filter.category.id.isNotEmpty
        ? filter.category.id
        : ShinigamiLnSite.statusPath(filter.status);
    if (base == null) return _page(ShinigamiLnSite.novelListPath, page);
    final stories = await _page(base, page);
    if (base == ShinigamiLnSite.originalListPath) return stories;
    return _catalog.withoutManga(stories);
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(site.bookPath(id), const {}) as String;
    final json = _parse.story(html, id: id);
    if (json['name'].toString().isEmpty) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(json);
  }

  /// Cả danh mục nằm gọn trong một lượt lọc -> trang 2 trở đi rỗng.
  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async =>
      page > 1 ? const [] : _catalog.search(keyword);

  /// "Tự sáng tác" là danh sách riêng của site, đưa lên đầu như một thể loại.
  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get(ShinigamiLnSite.genreIndexPath, const {}) as String;
    return _map.categories([
      {'id': ShinigamiLnSite.originalListPath, 'name': 'Tự sáng tác'},
      ..._parse.categories(html),
    ]);
  }

  Future<List<Story>> _page(String base, int page) async {
    final html = await get(site.pagePath(base, page), const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Danh sách chương **đầy đủ** nằm trong trang chi tiết -> chỉ trang 1 có
  /// dữ liệu, trang sau rỗng để trang chi tiết dừng tải thêm.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async =>
      page > 1 ? const [] : _loadChapters(bookId);

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async => [
    for (final c in await _loadChapters(bookId)) ChapterNavItem.fromChapter(c),
  ];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(site.chapterPath(id), const {}) as String;
    final json = _parse.chapterContent(html, id: id);
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    json['index'] = await _indexOf(json['book_id'].toString(), id);
    return _map.chapterContent(json, fallbackId: id);
  }

  Future<List<Chapter>> _loadChapters(String bookId) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    return _chapterLists[bookId] = _map.chapters(_parse.chapters(html));
  }

  /// Số thứ tự của chương trong danh sách đã trải phẳng. Chưa có trong bộ nhớ
  /// (mở thẳng chương, hoặc chương mới ra) thì tải lại trang chi tiết một lần.
  /// Tải lỗi -> 0: nội dung vẫn đọc được, chỉ mất số chương cho "Đang đọc".
  Future<int> _indexOf(String bookId, String chapterId) async {
    final cached = _find(_chapterLists[bookId], chapterId);
    if (cached > 0 || bookId.isEmpty) return cached;
    try {
      return _find(await _loadChapters(bookId), chapterId);
    } on ApiException {
      return 0;
    }
  }

  static int _find(List<Chapter>? chapters, String id) {
    for (final c in chapters ?? const <Chapter>[]) {
      if (c.id == id) return c.index;
    }
    return 0;
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Site đọc chay: đăng nhập Facebook chỉ để bình luận, không lưu tiến độ.
  // Cờ trong `SourceCapabilities` đã ẩn mấy màn này, phần dưới chỉ là hợp đồng.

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
