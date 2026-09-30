import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../api_types.dart';
import '../../json.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../../source/source_http.dart';
import 'truyendichspace_mapper.dart';
import 'truyendichspace_parser.dart';
import 'truyendichspace_site.dart';

/// Nguồn **TruyenDichAI** (`truyendich.space`) — truyện dịch, dịch AI và
/// convert. Next.js trên JSON API: danh sách/chi tiết/chương đọc API, riêng
/// nội dung chương cào trang HTML (API hay đòi Turnstile).
const NovelSource kTruyenDichSpaceSource = NovelSource(
  id: 'truyendich-space', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'TruyenDichAI',
  host: 'truyendich.space',
  description: 'Truyện dịch & dịch AI tiếng Việt (JSON API)',
  capabilities: SourceCapabilities(
    // `/api/explore` gộp được sort + trạng thái + thể loại trong một lượt.
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    categoryFilter: true,
    statusFilter: true,
    search: true, // /api/novels/search?q=
    ranking: false, // chỉ có top 100 lượt xem — đã có ở sort "Đọc nhiều"
    register: false,
    readingSync: false,
  ),
  build: _buildTruyenDichSpace,
);

NovelBackend _buildTruyenDichSpace() =>
    TruyenDichSpaceBackend(site: kTruyenDichSpaceSite);

/// Client `truyendich.space` — [unwrap] trả JSON đã giải mã, hoặc HTML thô
/// (trang đọc chương) khi body không phải JSON.
class TruyenDichSpaceBackend extends NovelBackend with SourceHttp {
  TruyenDichSpaceBackend({required this.site, http.Client? client})
    : _map = TruyenDichSpaceMapper(site: site),
      httpClient = client ?? http.Client();

  final TruyenDichSpaceSite site;
  final TruyenDichSpaceParser _parse = const TruyenDichSpaceParser();
  final TruyenDichSpaceMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenDichAI';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept':
        'application/json,text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
  };

  @override
  Future<dynamic> unwrap(http.Response res) async {
    final code = res.statusCode;
    // API chặn tần suất khá gắt (~10 request dồn dập là dính 429).
    if (code == 429) {
      throw const ApiException(
        'Nguồn đang giới hạn lượt truy cập, thử lại sau ít phút.',
        statusCode: 429,
      );
    }
    if (code < 200 || code >= 300) {
      throw ApiException('Máy chủ trả về lỗi $code.', statusCode: code);
    }
    // Trang đọc chương là HTML ~100KB — khỏi thử giải JSON (tốn một isolate).
    final isJson = res.headers['content-type']?.contains('json') ?? false;
    if (isJson) return decodeBody(res);
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) => _stories(
    TruyenDichSpaceSite.explorePath,
    site.exploreQuery(filter, page),
  );

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final json = await get(site.novelPath(id), const {});
    if (json is! JsonMap || Json.text(json['title']).isEmpty) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(json);
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories(TruyenDichSpaceSite.searchPath, {
      'q': q,
      'page': page,
      'size': TruyenDichSpaceSite.pageSize,
    });
  }

  @override
  Future<List<Category>> fetchCategories() async =>
      _map.categories(await get(TruyenDichSpaceSite.categoriesPath, const {}));

  /// `/api/authors/{slug}` trả **mọi** truyện một lượt -> trang 2 trở đi rỗng
  /// (trả lại trang 1 là danh sách lặp vô tận).
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    if (authorId.isEmpty || page > 1) return const [];
    final json = await get(site.authorPath(authorId), const {});
    return json is JsonMap ? _map.stories(json['novels']) : const [];
  }

  /// Envelope phân trang `{total, page, size, items}` -> truyện.
  Future<List<Story>> _stories(String path, Map<String, dynamic> query) async {
    final json = await get(path, query);
    return json is JsonMap ? _map.stories(json['items']) : const [];
  }

  // --------------------------------------------------------------- Chương

  /// Mỗi [page] là 200 chương; trang vượt tổng trả rỗng -> trang chi tiết tự
  /// dừng tải thêm.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async =>
      (await _chapterPage(bookId, page)).chapters;

  /// Đi hết các trang chương (tuần tự cho đỡ dính 429) tới khi đủ `total`,
  /// hoặc gặp trang rỗng/lặp lại.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final seen = <String>{};
    final nav = <ChapterNavItem>[];
    for (var page = 1; ; page++) {
      final (:chapters, :total) = await _chapterPage(bookId, page);
      final fresh = chapters.where((c) => seen.add(c.id)).toList();
      if (fresh.isEmpty) break;
      nav.addAll(fresh.map(ChapterNavItem.fromChapter));
      if (nav.length >= total) break;
    }
    return nav;
  }

  Future<({List<Chapter> chapters, int total})> _chapterPage(
    String bookId,
    int page,
  ) async {
    final json = await get(site.chaptersPath(bookId), {
      'page': page,
      'size': TruyenDichSpaceSite.chapterPageSize,
    });
    if (json is! JsonMap) return (chapters: const <Chapter>[], total: 0);
    return (
      chapters: _map.chapterList(json['items'], slug: bookId),
      total: Json.integer(json['total']),
    );
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(site.chapterPagePath(id), const {});
    final json = html is String ? _parse.chapterContent(html, id: id) : null;
    if (json == null || (json['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Site có đăng nhập Google nhưng app đọc chay: không tài khoản, không lưu
  // tiến độ. Cờ trong `SourceCapabilities` đã ẩn mấy màn này.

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
