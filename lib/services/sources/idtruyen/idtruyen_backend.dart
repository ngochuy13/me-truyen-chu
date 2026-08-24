import 'package:http/http.dart' as http;

// ignore_for_file: prefer_initializing_formals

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
import 'idtruyen_mapper.dart';
import 'idtruyen_parser.dart';
import 'idtruyen_site.dart';

/// Nguồn **IDTruyen** (`idtruyen.com`) — WordPress render HTML phía server.
/// Danh sách card `comic-item`, chi tiết khối `.info`, chương bảng
/// `.list-chapter`, nội dung prose `#chapter-c`.
///
/// ⚠️ Trang phải gọi với UA Windows đề phòng máy chủ trả 406 với UA Mac/khác.
const NovelSource kIdtruyenSource = NovelSource(
  id: 'idtruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'IDTruyen',
  host: 'idtruyen.com',
  description: 'Truyện chữ tiếng Việt (WordPress)',
  capabilities: SourceCapabilities(
    sorts: [
      SortOption.latest,
      SortOption.mostRead,
      SortOption.topRated,
    ],
    register: false,
    ranking: false, // không có bảng xếp hạng thật
    statusFilter: false, // có trang /truyen-hoan-thanh nhưng không có "đang ra"
    categoryFilter: true, // /the-loai/{slug}
    search: true, // /?s={keyword}
    readingSync: false,
  ),
  build: _buildIdtruyen,
);

NovelBackend _buildIdtruyen() => IdtruyenBackend(site: kIdtruyenSite);

class IdtruyenBackend extends NovelBackend with SourceHttp {
  final IdtruyenSite _site;
  final IdtruyenParser _parse;
  final IdtruyenMapper _map;

  IdtruyenBackend({
    required IdtruyenSite site,
    http.Client? client,
  }) : _site = site,
       _parse = const IdtruyenParser(),
       _map = const IdtruyenMapper(),
       httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'IDTruyen';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    // Máy chủ trả 406 Not Acceptable cho UA Mac trong một số request — dùng UA
    // Windows để cào ổn định mọi trang.
    'user-agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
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
    return await decodeBody(res) ?? res.body;
  }

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final category = filter.category.id;
    final path = category.isNotEmpty
        ? _site.genrePath(category)
        : _site.lists[filter.sort] ?? _site.lists[SortOption.latest]!;
    final html = await get(path, const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html = await get('', {'s': q}) as String;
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
    // Trang lạ (soft 404) trả HTML hợp lệ nhưng không có tên -> báo lỗi.
    if (data['name']?.toString().isEmpty ?? true) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final items = await _chapterItems(bookId);
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final items = await _chapterItems(bookId);
    return _map
        .chapterNavs(items)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  /// Bảng `.list-chapter` trên trang chi tiết liệt kê đủ toàn bộ chương một
  /// lần (truyện dài tới vài nghìn chương) — không phân trang.
  Future<List<JsonMap>> _chapterItems(String bookId) async {
    final html = await get(_site.bookPath(bookId), const {}) as String;
    return _parse.chapters(html, bookSlug: bookId);
  }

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
  //
  // Site đọc chay: không đăng nhập, không lưu tiến độ. Cờ trong
  // `SourceCapabilities` đã ẩn hết mấy màn này, phần dưới chỉ là hợp đồng.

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
