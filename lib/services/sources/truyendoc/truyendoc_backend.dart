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
import 'truyendoc_mapper.dart';
import 'truyendoc_parser.dart';
import 'truyendoc_site.dart';

/// Nguồn `truyendoc.vn` (Truyện Đọc) — WordPress, HTML thuần.
const NovelSource kTruyenDocSource = NovelSource(
  id: 'truyendoc', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Đọc',
  host: 'truyendoc.vn',
  description: 'Truyện chữ tiếng Việt (kho WordPress)',
  capabilities: SourceCapabilities(
    // Site không có danh sách phân trang SSR — màn Danh sách chỉ lấy homepage.
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    // Không lọc trạng thái / thể loại qua URL.
    statusFilter: false,
    categoryFilter: false,
    // Tìm kiếm trả trang rỗng SSR.
    search: false,
    readingSync: false, // không đồng bộ tiến độ -> lưu cục bộ
  ),
  build: _buildTruyenDoc,
);

NovelBackend _buildTruyenDoc() => TruyenDocBackend(site: kTruyenDocSite);

/// Client `truyendoc.vn` — [unwrap] trả HTML thô, parser bóc ra.
class TruyenDocBackend extends NovelBackend with SourceHttp {
  TruyenDocBackend({required this.site, http.Client? client})
    : _map = const TruyenDocMapper(),
      httpClient = client ?? http.Client();

  final TruyenDocSite site;
  final TruyenDocParser _parse = const TruyenDocParser();
  final TruyenDocMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenDoc';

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
    // Site không phân trang danh sách — chỉ lấy truyện từ homepage.
    if (page > 1) return const [];
    final html = await get(site.homePath, const {}) as String;
    return _map.stories(_parse.homeStories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async =>
      const [];

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(site.bookPath(id), const {}) as String;
    final json = _parse.story(html, fallbackId: id);
    if (json['name'].toString().isEmpty) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(json);
  }

  @override
  Future<List<Category>> fetchCategories() async => const [];

  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    final html = await get(site.authorPath(authorId), const {}) as String;
    return _map.stories(_parse.homeStories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Id chương là `{slug}/{chapterSlug}`.
  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final slug = id.split('/').first;
    final chapterSlug = TruyenDocParser.chapterSlugOf(id);
    if (chapterSlug.isEmpty) {
      throw const ApiException('Sai định dạng id chương.');
    }
    final html =
        await get(site.chapterPath(slug, chapterSlug), const {}) as String;
    final json = _parse.chapterContent(html, storyId: slug)..['id'] = id;
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  /// Trang chi tiết nhúng danh sách chương (1 trang).
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    return _map.chapters(_parse.chapters(html, storyId: bookId));
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final chapters = await fetchChapters(bookId);
    return chapters
        .map(ChapterNavItem.fromChapter)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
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
