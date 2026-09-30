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
import 'truyenmoiaz_mapper.dart';
import 'truyenmoiaz_parser.dart';
import 'truyenmoiaz_site.dart';

/// Nguồn `truyenmoiaz.com` — WordPress theme tự chế.
const NovelSource kTruyenMoaZSource = NovelSource(
  id: 'truyenmoiaz', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Moa Z',
  host: 'truyenmoiaz.com',
  description: 'Truyện chữ convert tiếng Việt',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    search: true,
    ranking: false,
    statusFilter: false,
    categoryFilter: true, // trang chủ liệt kê đủ `/the-loai/{slug}` để filter
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => TruyenMoaZBackend(site: kTruyenMoaZSite);

/// Client `truyenmoiaz.com` — [unwrap] trả HTML thô, parser bóc ra.
class TruyenMoaZBackend extends NovelBackend with SourceHttp {
  TruyenMoaZBackend({required this.site, http.Client? client})
    : _map = const TruyenMoaZMapper(),
      httpClient = client ?? http.Client();

  final TruyenMoaZSite site;
  final TruyenMoaZParser _parse = const TruyenMoaZParser();
  final TruyenMoaZMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenMoaZ';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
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

  /// WordPress phân trang cookie—chúng ta không giữ cookie, nên tham số `page`
  /// không ổn định; site trả trang mới nhất là đủ cho nguồn đọc chay.
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final category = filter.category.id;
    final base = category.isNotEmpty
        ? site.categoryPath(category)
        : site.listPath(filter.sort);
    final html = await get(base, const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html = await get('', {'s': q}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(site.bookPath(id), const {}) as String;
    final json = _parse.story(html, fallbackId: id);
    if (json.isEmpty) throw const ApiException('Không tìm thấy truyện.');
    return _map.story(json);
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get('', const {}) as String;
    return _map.categories(_parse.categories(html));
  }

  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    final html = await get(site.authorPath(authorId), const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    return _map.chapters(_parse.chapters(html, storyId: bookId));
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final list = await fetchChapters(bookId);
    return list
        .map(ChapterNavItem.fromChapter)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final parts = id.split('/');
    final slug = parts.first;
    final n = parts.length > 1
        ? int.tryParse(parts[1].replaceFirst('chuong-', '')) ?? 0
        : 0;
    final html = await get(site.chapterPath(slug, n), const {}) as String;
    final json = _parse.chapterContent(html, storyId: slug)..['id'] = id;
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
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
