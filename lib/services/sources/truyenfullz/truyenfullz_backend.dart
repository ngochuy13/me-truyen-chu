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
import 'truyenfullz_mapper.dart';
import 'truyenfullz_parser.dart';
import 'truyenfullz_site.dart';

/// Nguồn `truyenfullz.com` — site HTML thuần.
const NovelSource kTruyenFullzSource = NovelSource(
  id: 'truyenfullz', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'TruyenFullz',
  host: 'truyenfullz.com',
  description: 'Truyện chữ tiếng Việt (Convert/Dịch)',
  capabilities: SourceCapabilities(
    // Site không hiểu query sort qua URL (kết quả cố định) -> chỉ 1 sort mặc định.
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    // Không lọc trạng thái qua URL; lọc thể loại qua /the-loai/{slug}.
    statusFilter: false,
    categoryFilter: true,
    readingSync: false, // không đồng bộ tiến độ -> lưu cục bộ
  ),
  build: _buildTruyenFullz,
);

NovelBackend _buildTruyenFullz() => TruyenFullzBackend(site: kTruyenFullzSite);

/// Client `truyenfullz.com` — [unwrap] trả HTML thô, parser bóc ra.
class TruyenFullzBackend extends NovelBackend with SourceHttp {
  TruyenFullzBackend({required this.site, http.Client? client})
    : _map = const TruyenFullzMapper(),
      httpClient = client ?? http.Client();

  final TruyenFullzSite site;
  final TruyenFullzParser _parse = const TruyenFullzParser();
  final TruyenFullzMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenFullz';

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
    // Lọc thể loại qua URL riêng `/the-loai/{slug}` (site không nhận tham số
    // category trên /tat-ca). Không chọn thể loại thì về danh sách toàn bộ.
    final path = filter.category.id.isNotEmpty
        ? site.categoryPath(filter.category.id)
        : site.allPath;
    final html = await get(path, {'page': page}) as String;
    return _map.stories(_parse.gridStories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html =
        await get(site.searchPath, {'key_word': q, 'page': page}) as String;
    return _map.stories(_parse.searchStories(html));
  }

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
    // Trang tác giả dùng khuôn danh sách `.story-item`.
    return _map.stories(_parse.gridStories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Id chương là `{slug}/{n}` — bóc slug để dựng URL đọc.
  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final parts = id.split('/');
    final slug = parts.first;
    final n = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final html = await get(site.chapterPath(slug, n), const {}) as String;
    final json = _parse.chapterContent(html, storyId: slug)..['id'] = id;
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  /// Trang chi tiết nhúng toàn bộ chương -> tải 1 lần cho cả list.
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
