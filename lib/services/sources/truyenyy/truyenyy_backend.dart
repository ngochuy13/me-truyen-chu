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
import 'truyenyy_mapper.dart';
import 'truyenyy_parser.dart';
import 'truyenyy_site.dart';

/// Nguồn **Truyện YY** (`truyenyy.mobi`) — WordPress render server thuần, tự cào
/// HTML. Cấu trúc danh sách giống dòng truyenfull nhưng id chương là số nguyên
/// nên dựng source riêng.
const NovelSource kTruyenYySource = NovelSource(
  id: 'truyenyy', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện YY',
  host: 'truyenyy.mobi',
  description: 'Truyện chữ tiếng Việt (WordPress)',
  capabilities: SourceCapabilities(
    // Chỉ có danh sách "mới cập nhật"; không đọc nhiều / BXH.
    sorts: [SortOption.latest],
    // Lọc thể loại qua `/tag/{slug}/`.
    categoryFilter: true,
    ranking: false,
    readingSync: false, // không có tài khoản -> "Đang đọc" lưu cục bộ
  ),
  build: _buildTruyenYy,
);

NovelBackend _buildTruyenYy() => TruyenYyBackend(site: kTruyenYySite);

/// Client `truyenyy.mobi` — [unwrap] trả HTML thô, parser bóc ra.
class TruyenYyBackend extends NovelBackend with SourceHttp {
  TruyenYyBackend({required this.site, http.Client? client})
    : _map = const TruyenYyMapper(),
      httpClient = client ?? http.Client();

  final TruyenYySite site;
  final TruyenYyParser _parse = const TruyenYyParser();
  final TruyenYyMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenYy';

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
    // Lọc thể loại -> trang tag.
    if (filter.category.id.isNotEmpty) {
      return _stories(site.tagPath(filter.category.id, page));
    }
    return _stories(site.listPath(page));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    // WordPress `/?s={keyword}` — search results render `.row itemscope` giống
    // trang danh sách.
    final html = page <= 1
        ? await get('', {'s': q}) as String
        : await get('page/$page/', {'s': q}) as String;
    return _map.stories(_parse.stories(html));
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
    if (authorId.isEmpty) return const [];
    return _stories(site.authorPath(authorId, page));
  }

  Future<List<Story>> _stories(String path) async {
    final html = await get(path, const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Danh sách chương nằm gọn trong trang chi tiết (không phân trang).
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    return _map.chapters(_parse.chapters(html));
  }

  /// Modal nhảy chương dùng chính danh sách từ trang chi tiết.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final chapters = await fetchChapters(bookId);
    return chapters
        .map(ChapterNavItem.fromChapter)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(site.chapterPath(id), const {}) as String;
    final json = _parse.chapterContent(html, id: id);
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Site đọc chay: không đăng nhập, không lưu tiến độ. Cờ trong
  // `SourceCapabilities` đã ẩn mấy màn này, phần dưới chỉ là hợp đồng.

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
