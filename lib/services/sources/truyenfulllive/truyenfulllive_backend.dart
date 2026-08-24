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
import 'truyenfulllive_mapper.dart';
import 'truyenfulllive_parser.dart';
import 'truyenfulllive_site.dart';

/// Nguồn **Truyện Full Live** (`truyenfull.live`) — clone của họ truyenfull,
/// HTML SSR thuần: danh sách `/danh-sach/truyen-moi/trang-{n}`, chi tiết
/// `/{slug}/`, chương + nội dung chương đều inline SSR.
const NovelSource kTruyenFullLiveSource = NovelSource(
  id: 'truyenfulllive', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Full Live',
  host: 'truyenfull.live',
  description: 'Truyện chữ tiếng Việt (SSR)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: true, // /the-loai/{slug}
    search: true, // /tim-kiem?tukhoa=...
    readingSync: false,
  ),
  build: _buildTruyenFullLive,
);

NovelBackend _buildTruyenFullLive() =>
    TruyenFullLiveBackend(site: kTruyenFullLiveSite);

class TruyenFullLiveBackend extends NovelBackend with SourceHttp {
  TruyenFullLiveBackend({required TruyenFullLiveSite site, http.Client? client})
    : _site = site,
      _parse = const TruyenFullLiveParser(),
      _map = TruyenFullLiveMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  final TruyenFullLiveSite _site;
  final TruyenFullLiveParser _parse;
  final TruyenFullLiveMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'TruyệnFullLive';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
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

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final category = filter.category.id;
    final html = category.isNotEmpty
        ? await get(_site.genrePath(category, page: page), const {}) as String
        : await get(_site.listPagePath(sort: filter.sort, page: page),
            const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html = await get(
      _site.searchPath(q),
      page > 1 ? {'page': page} : const {},
    ) as String;
    return _map.stories(_parse.searchResults(html));
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get('', const {}) as String;
    return _map.categories(_parse.categories(html));
  }

  @override
  Future<List<Story>> fetchStoriesByAuthor(String authorId) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final data = _parse.story(html, id: id);
    if (data['name']?.toString().isEmpty ?? true) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(_site.bookPath(bookId), const {}) as String;
    final items = _parse.chapters(html, bookId: bookId)
      ..sort((a, b) => Json.integer(b['index']).compareTo(Json.integer(a['index'])));
    final start = (page - 1) * _pageSize;
    final slice = start >= items.length
        ? const <JsonMap>[]
        : items.sublist(
            start,
            (start + _pageSize).clamp(0, items.length),
          );
    return _map.chapters(slice);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final html = await get(_site.bookPath(bookId), const {}) as String;
    final items = _parse.chapters(html, bookId: bookId);
    return _map
        .chapterNavs(items)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  static const int _pageSize = 500;

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(_site.chapterPath(id), const {}) as String;
    final data = _parse.chapterContent(html, id: id);
    if ((data['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc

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
