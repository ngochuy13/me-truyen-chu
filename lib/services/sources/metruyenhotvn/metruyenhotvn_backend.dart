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
import 'metruyenhotvn_mapper.dart';
import 'metruyenhotvn_parser.dart';
import 'metruyenhotvn_site.dart';

/// Nguồn `metruyenhotvn.com` — site PHP Laravel theme tự chế (không phải
/// Madara). Danh sách/chi tiết/chương cào HTML; danh sách chương đầy đủ lấy qua
/// AJAX JSON `ajax/list-chapter?story={slug}&chapter={n}` (trả toàn bộ chương
/// trong một `<select>`, sắp tăng dần).
const NovelSource kMetruyenHotVNSource = NovelSource(
  id: 'metruyenhotvn', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'MetruyenHotVN',
  host: 'metruyenhotvn.com',
  description: 'Truyện chữ tiếng Việt (Laravel, theme riêng)',
  capabilities: SourceCapabilities(
    sorts: [
      SortOption.latest,
      SortOption.mostRead,
      SortOption.newest,
      SortOption.topRated,
      SortOption.mostCommented,
    ],
    register: false,
    ranking: false, // không có bảng xếp hạng thật
    statusFilter: true, // /danh-sach/truyen-full vs truyen-moi-cap-nhat
    categoryFilter: true, // /the-loai/{slug}
    search: true, // /tim-truyen?q=...
    readingSync: false,
  ),
  build: _buildMetruyenHotVN,
);

NovelBackend _buildMetruyenHotVN() =>
    MetruyenHotVNBackend(site: kMetruyenHotVNSite);

class MetruyenHotVNBackend extends NovelBackend with SourceHttp {
  final MetruyenHotVNSite _site;
  final MetruyenHotVNParser _parse;
  final MetruyenHotVNMapper _map;

  MetruyenHotVNBackend({required MetruyenHotVNSite site, http.Client? client})
    : _site = site,
      _parse = const MetruyenHotVNParser(),
      _map = MetruyenHotVNMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'MetruyenHotVN';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept':
        'text/html,application/xhtml+xml,application/xml,application/json;q=0.9,*/*;q=0.8',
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
    final decoded = await decodeBody(res);
    if (decoded != null) return decoded;
    return res.body;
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
        : _site.sortPath(filter.sort);
    final html = await get(path, {if (page > 1) 'page': page}) as String;
    return _map.stories(_parse.rows(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html = await get('tim-truyen', {
      'q': q,
      if (page > 1) 'page': page,
    }) as String;
    return _map.stories(_parse.stories(html));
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

  /// AJAX trả toàn bộ chương một lần — bóc `html` (một `<select>`) trong
  /// envelope `{status, html}` rồi đọc từng `<option>`.
  Future<List<JsonMap>> _chapterItems(String bookId) async {
    final data = await get('ajax/list-chapter', {
      'story': bookId,
      'chapter': '1', // endpoint cần một chapter hợp lệ làm mốc
    });
    final html = data is Map ? Json.text(data['html']) : data.toString();
    return _parse.chapters(html, storyId: bookId);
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
