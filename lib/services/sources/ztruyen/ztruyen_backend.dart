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
import 'ztruyen_mapper.dart';
import 'ztruyen_parser.dart';
import 'ztruyen_site.dart';

/// Nguồn **Ztruyen** (`ztruyen.vn`) — WordPress theme `truyenbiz`, render HTML
/// phía server. Danh sách card `a.story-card-item` (home) hoặc bài `hentry`
/// (thể loại); chi tiết khối `.meta-value` + `#story-desc`; danh sách chương
/// đầy đủ lấy từ ajax `theme_get_chaps` (POST `admin-ajax.php`); nội dung
/// chương prose `#chap-content-box`.
const NovelSource kZtruyenSource = NovelSource(
  id: 'ztruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'ZTruyen',
  host: 'ztruyen.vn',
  description: 'Truyện chữ tiếng Việt (WordPress)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: true, // /the-loai/{slug} + term phẳng
    search: true, // /?s={keyword}
    readingSync: false,
  ),
  build: _buildZtruyen,
);

NovelBackend _buildZtruyen() => ZtruyenBackend(site: kZtruyenSite);

class ZtruyenBackend extends NovelBackend with SourceHttp {
  final ZtruyenSite _site;
  final ZtruyenParser _parse;
  final ZtruyenMapper _map;

  ZtruyenBackend({
    required ZtruyenSite site,
    http.Client? client,
  }) : _site = site,
       _parse = const ZtruyenParser(),
       _map = const ZtruyenMapper(),
       httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'ZTruyen';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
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
    if (category.isNotEmpty) {
      // Trang thể loại: /the-loai/{slug}/page/{n}/ (WordPress term archive).
      final path = page <= 1
          ? _site.categoryPath(category)
          : '${_site.categoryPath(category)}/page/$page';
      final html = await get(path, const {}) as String;
      return _map.stories(_parse.stories(html));
    }
    // Home: ?paged={n}.
    final html = await get('', page <= 1 ? const {} : {'paged': page}) as String;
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
    // Ajax trả DESC (mới nhất trước) — đảo về thứ tự đọc tự nhiên tăng dần.
    return _map.chapters(items)..sort((a, b) => a.index.compareTo(b.index));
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

  /// Lấy **toàn bộ** danh sách chương: đọc trang chi tiết để lấy `post_id` +
  /// nonce, rồi POST ajax `theme_get_chaps` theo từng trang (52 chương/trang)
  /// cho tới khi hết.
  Future<List<JsonMap>> _chapterItems(String bookId) async {
    final detail = await get(_site.bookPath(bookId), const {}) as String;
    final setup = _parse.chapterSetup(detail);
    final postId = setup['postId'] ?? '';
    final nonce = setup['nonce'] ?? '';
    final ajaxUrl = setup['ajaxUrl'] ?? '';
    if (postId.isEmpty || nonce.isEmpty || ajaxUrl.isEmpty) return const [];

    final items = <JsonMap>[];
    var page = 1;
    while (true) {
      final data = await _chaptersPage(ajaxUrl, postId, nonce, page);
      final rows = _parse.ajaxChapters(data, bookSlug: bookId);
      // Ajax trả href tuyệt đối (`https://ztruyen.vn/...`) — rút về path.
      for (final row in rows) {
        row['id'] = _stripBase(row['id']?.toString() ?? '');
      }
      items.addAll(rows);
      if (rows.length < 52) break; // hết trang, không còn chương sau
      page += 1;
    }
    return items;
  }

  /// Rút prefix gốc site khỏi URL chương (`https://ztruyen.vn/...`) về path
  /// tương đối `{slug}/{slug}-chuong-{n}-.../` (bỏ luôn dấu `/` đầu).
  String _stripBase(String id) {
    final base = _site.baseUrl;
    var relative = id.startsWith(base) ? id.substring(base.length) : id;
    if (relative.startsWith('/')) relative = relative.substring(1);
    return relative;
  }

  /// POST form ajax `theme_get_chaps` — trả HTML các `.chap-item`.
  Future<String> _chaptersPage(
    String ajaxUrl,
    String postId,
    String nonce,
    int page,
  ) async {
    final body = {
      'action': 'theme_get_chaps',
      'nonce': nonce,
      'post_id': postId,
      'page': '$page',
      'vip': '0',
      'per_page': '52',
      'order': 'DESC',
      's': '',
    };
    final uri = Uri.parse(ajaxUrl);
    final res = await httpClient
        .post(
          uri,
          headers: {
            ...headers(auth: false, json: false),
            'content-type': 'application/x-www-form-urlencoded',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    final decoded = await decodeBody(res);
    if (decoded is Map) {
      final html = (decoded['data'] as Map?)?['html'];
      return html?.toString() ?? '';
    }
    return '';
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
