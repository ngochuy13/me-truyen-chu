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
import 'truyenchutop_mapper.dart';
import 'truyenchutop_parser.dart';
import 'truyenchutop_site.dart';

/// Nguồn **Truyện Chữ Top** (`truyenchu.top`) — WordPress render server thuần,
/// theme `vdtnovel`, tự cào HTML. Điểm đặc biệt: danh sách chương **phân trang
/// AJAX** — chỉ 50 chương đầu nằm trong trang chi tiết, phần còn lại gọi
/// `POST admin-ajax.php` (form `tw_ajax`) trả JSON.
const NovelSource kTruyenChuTopSource = NovelSource(
  id: 'truyenchutop', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Chữ Top',
  host: 'truyenchu.top',
  description: 'Truyện chữ tiếng Việt (WordPress)',
  capabilities: SourceCapabilities(
    // Lướt = trang chủ (không phân trang); lọc thể loại qua `/category/`.
    sorts: [SortOption.latest],
    categoryFilter: true,
    // Trang "lọc trạng thái" 404; không BXH; không tài khoản.
    statusFilter: false,
    ranking: false,
    register: false,
    readingSync: false,
  ),
  build: _buildTruyenChuTop,
);

NovelBackend _buildTruyenChuTop() =>
    TruyenChuTopBackend(site: kTruyenChuTopSite);

/// Client `truyenchu.top` — [unwrap] trả HTML thô, parser bóc ra; riêng danh
/// sách chương dài gọi POST admin-ajax (JSON) rồi đọc `list_chap`.
class TruyenChuTopBackend extends NovelBackend with SourceHttp {
  TruyenChuTopBackend({required this.site, http.Client? client})
    : _map = const TruyenChuTopMapper(),
      httpClient = client ?? http.Client();

  final TruyenChuTopSite site;
  final TruyenChuTopParser _parse = const TruyenChuTopParser();
  final TruyenChuTopMapper _map;

  /// Nhớ id post (cho AJAX) để khỏi tải lại trang chi tiết mỗi lần lật chương.
  String _postIdCache = '';

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenChuTop';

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
    // Lọc thể loại -> trang category (phân trang WP chuẩn).
    if (filter.category.id.isNotEmpty) {
      return _stories(site.categoryPath(filter.category.id, page));
    }
    // Lướt chung -> trang chủ (không phân trang; mọi page trả cùng trang).
    return _stories(site.listPath());
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories(site.searchPath(q, page));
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

  Future<List<Story>> _stories(String path) async {
    final html = await get(path, const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Trang 1 = 50 chương đầu nằm sẵn trong trang chi tiết; trang `>1` = gọi
  /// AJAX `admin-ajax` lấy tiếp 50 chương tiếp theo.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    if (page <= 1) {
      return _map.chapters(_parse.chapters(html));
    }
    final listChap = await _ajaxChapterPage(html, page);
    return _map.chapters(_parse.chapters(listChap));
  }

  /// Modal nhảy chương cần **cả** danh sách — gộp hết mọi trang AJAX về.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    final all = <Chapter>[..._map.chapters(_parse.chapters(html))];
    final total = _parse.story(html, id: bookId)['chapters'] as int? ?? 0;
    final pages = (total / 50).ceil();
    for (var p = 2; p <= pages; p++) {
      final listChap = await _ajaxChapterPage(html, p);
      all.addAll(_map.chapters(_parse.chapters(listChap)));
    }
    // Chống trùng nếu trang AJAX lặp lại khuôn chương đã có ở trang 1.
    final seen = <String>{};
    final nav = <ChapterNavItem>[];
    for (final c in all) {
      if (seen.add(c.id)) {
        nav.add(ChapterNavItem.fromChapter(c));
      }
    }
    return nav..sort((a, b) => a.number.compareTo(b.number));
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

  // ------------------------------------------------------- AJAX danh sách chương

  /// Nạp tiếp 50 chương từ `POST /wp-admin/admin-ajax.php`. Id post (`?p=`) đọc
  /// từ trang chi tiết [detailHtml] (hoặc từ cache) — form gửi
  /// `action=tw_ajax&type=pagination&id={postId}&page={n}`, đáp JSON
  /// `{"list_chap": "<html>"}`.
  Future<String> _ajaxChapterPage(String detailHtml, int page) async {
    final postId = _postIdCache.isNotEmpty
        ? _postIdCache
        : _parse.postId(detailHtml);
    if (postId.isEmpty) return '';
    _postIdCache = postId;

    final body = 'action=tw_ajax&type=pagination&id=$postId&page=$page';
    final res = await httpClient
        .post(
          Uri.parse(site.ajaxUrl),
          headers: {
            ...headers(auth: false, json: false),
            'content-type': 'application/x-www-form-urlencoded; charset=UTF-8',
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
    final obj = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    return (obj is Map && obj['list_chap'] is String)
        ? obj['list_chap'] as String
        : '';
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
