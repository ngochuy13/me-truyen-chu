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
import 'truyenkimdung_mapper.dart';
import 'truyenkimdung_parser.dart';
import 'truyenkimdung_site.dart';

/// Nguồn **Truyện Kim Dung** (`truyenkimdung.net`) — thư viện truyện võ hiệp
/// Kim Dung SSR tự cào. Truyện `/truyen/{slug}/`, chương `/truyen/{slug}/hoi-{n}-.../`.
const NovelSource kTruyenKimDungSource = NovelSource(
  id: 'truyenkimdung', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Kim Dung',
  host: 'truyenkimdung.net',
  description: 'Truyện võ hiệp Kim Dung (SSR)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: false,
    search: false,
    readingSync: false,
  ),
  build: _buildTruyenKimDung,
);

NovelBackend _buildTruyenKimDung() =>
    TruyenKimDungBackend(site: kTruyenKimDungSite);

class TruyenKimDungBackend extends NovelBackend with SourceHttp {
  TruyenKimDungBackend({required TruyenKimDungSite site, http.Client? client})
    : _site = site,
      _parse = const TruyenKimDungParser(),
      _map = TruyenKimDungMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  final TruyenKimDungSite _site;
  final TruyenKimDungParser _parse;
  final TruyenKimDungMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'Truyện Kim Dung';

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

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    // Site không phân trang truyện — trang chủ liệt kê toàn bộ; trang >1 rỗng.
    if (page > 1) return const <Story>[];
    final html =
        await get(_site.listPath(sort: filter.sort), const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Category>> fetchCategories() async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final data = _parse.story(html, id: id);
    // Trang lạ (soft 404) trả HTML hợp lệ nhưng không có tên -> báo lỗi.
    if (data['name']?.toString().isEmpty ?? true) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    if (page > 1) return const <Chapter>[];
    final html = await get(_site.bookPath(bookId), const {}) as String;
    final items = _parse.chapters(html, bookId: bookId);
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(_site.chapterPath(id), const {}) as String;
    final data = _parse.chapterContent(html, id: id);
    if ((data['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  // ------------------------------------------------- Tìm kiếm / tài khoản

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async =>
      const [];

  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async => const [];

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
