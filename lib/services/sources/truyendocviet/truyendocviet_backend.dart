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
import 'truyendocviet_account_parser.dart';
import 'truyendocviet_mapper.dart';
import 'truyendocviet_parser.dart';
import 'truyendocviet_site.dart';

/// Nguồn `truyendocviet.shop` (Truyện Đọc Việt).
///
/// Hybrid: danh sách / chương / tìm kiếm qua JSON API (.NET), chi tiết & nội
/// dung chương qua trang SSR nhúng `window.__INITIAL_DATA__`.
const NovelSource kTruyenDocVietSource = NovelSource(
  id: 'truyendocviet', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Đọc Việt',
  host: 'truyendocviet.shop',
  description: 'Truyện chữ & sách nói tiếng Việt',
  capabilities: SourceCapabilities(
    // Filter API chỉ nhận newest/topviews/chapters — map latest→newest.
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    register: false, // đăng ký trên web, ngay trong luồng đăng nhập WebView
    ranking: false, // "Xem nhiều" đã dùng làm kiểu sắp xếp, không có BXH thật
    readingSync: false, // chưa nối lịch sử đọc của site -> "Đang đọc" cục bộ
  ),
  build: _buildTruyenDocViet,
  webLogin: kTruyenDocVietWebLogin,
);

NovelBackend _buildTruyenDocViet() =>
    TruyenDocVietBackend(site: kTruyenDocVietSite);

/// Client `truyendocviet.shop`. API trả JSON, trang SSR trả HTML — [unwrap]
/// thử JSON trước, rớt thì trả HTML để backend tự bóc `__INITIAL_DATA__`.
class TruyenDocVietBackend extends NovelBackend with SourceHttp {
  TruyenDocVietBackend({required TruyenDocVietSite site, http.Client? client})
    : _site = site,
      _map = TruyenDocVietMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  static const int _pageSize = 20;
  static const int _chapterPageSize = 100;

  final TruyenDocVietSite _site;
  final TruyenDocVietParser _parse = const TruyenDocVietParser();
  final TruyenDocVietAccountParser _account =
      const TruyenDocVietAccountParser();
  final TruyenDocVietMapper _map;

  /// Slug sách -> id số (cần cho `/chapters/listByBook`), gom từ SSR để khỏi
  /// tải lại trang chi tiết mỗi lần liệt kê chương.
  final Map<String, String> _bookNumericIds = {};

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'TruyenDocViet';

  /// Site chặn user-agent lạ trên trang chương (403) nên luôn đội UA trình duyệt.
  ///
  /// [authToken] ở nguồn này là chuỗi `Cookie` lấy từ WebView đăng nhập. Gửi
  /// kèm **mọi** request chứ không riêng request `auth`: quyền đọc chương VIP
  /// (đã mua / có VIP) nằm ở chính trang chương SSR, server đọc từ cookie.
  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'cookie': ?authToken,
    'accept':
        'text/html,application/xhtml+xml,application/json,application/xml;q=0.9,*/*;q=0.8',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
    // Server (.NET) từ chối POST nếu thiếu content-type JSON.
    if (json) 'content-type': 'application/json; charset=utf-8',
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
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final body = await get(_site.filterPath, {
      'page': page,
      'pageSize': _pageSize,
      'sort': _sort(filter.sort),
      if (filter.status != StatusFilter.all)
        'status': filter.status == StatusFilter.updating ? 'ongoing' : 'full',
      if (filter.category.id.isNotEmpty) 'categoryIds': filter.category.id,
    });
    return _map.stories(_parse.booksFromResults(_results(body)));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final body = await post(_site.searchPath, {'search': q});
    return _map.stories(_parse.booksFromResults(_results(body)));
  }

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final data = _parse.extractInitialData(html);
    final json = _parse.detailBook(data);
    if (json['name'].toString().isEmpty) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    final numeric = _parse.bookNumericId(data);
    if (numeric.isNotEmpty) _bookNumericIds[id] = numeric;
    return _map.story(json);
  }

  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    final html = await get('tac-gia/$authorId.html', const {}) as String;
    final data = _parse.extractInitialData(html);
    return _map.stories(_parse.authorBooks(data));
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get(_site.homePath, const {}) as String;
    final data = _parse.extractInitialData(html);
    return _map.categories(_parse.categories(data));
  }

  // --------------------------------------------------------------- Chương

  /// Id chương là `{slug}/{chapterId}` — bóc slug để dựng URL đọc.
  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final parts = id.split('/');
    final slug = parts.first;
    final chapterId = parts.length > 1 ? parts[1] : parts.first;
    final html =
        await get(_site.chapterPath(slug, chapterId), const {}) as String;
    final json = _parse.chapterContent(
      _parse.extractInitialData(html),
      slug: slug,
    );
    // Chương khoá trả rỗng có chủ đích -> để reader hiện màn hình khoá.
    if (json['paragraphs'].isEmpty && json['isLocked'] != true) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final items = await _chapters(bookId, page);
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final items = await _chapters(bookId, 1);
    final sorted =
        _map.chapterNavs(items).where((e) => e.id.isNotEmpty).toList()
          ..sort((a, b) => a.number.compareTo(b.number));
    return sorted;
  }

  Future<List<JsonMap>> _chapters(String bookId, int page) async {
    final numeric = await _numericBookId(bookId);
    final body = await post(_site.chaptersPath, {
      'bookId': numeric,
      'curPage': page,
      'pageSize': _chapterPageSize,
    });
    return _parse.chapters(_results(body), slug: bookId);
  }

  /// Lấy id số của sách — có sẵn trong bộ nhớ (sau fetchStoryDetail) hoặc bóc
  /// từ trang chi tiết khi cần (lần đầu mở từ danh sách).
  Future<String> _numericBookId(String slug) async {
    final cached = _bookNumericIds[slug];
    if (cached != null && cached.isNotEmpty) return cached;
    if (RegExp(r'^\d+$').hasMatch(slug)) return slug; // đã là id số
    final html = await get(_site.bookPath(slug), const {}) as String;
    final id = _parse.bookNumericId(_parse.extractInitialData(html));
    if (id.isEmpty) throw const ApiException('Không tìm thấy truyện.');
    _bookNumericIds[slug] = id;
    return id;
  }

  // ------------------------------------------------------- Tài khoản / đọc

  /// API đăng nhập/đăng ký bắt reCaptcha — chỉ đi được qua WebView
  /// ([kTruyenDocVietWebLogin]); màn Tài khoản không gọi tới hai hàm này.
  static const _kWebOnly = ApiException(
    'Truyện Đọc Việt chỉ cho đăng nhập trên web — bấm "Đăng nhập trên web".',
  );

  @override
  Future<void> login(String email, String password) async => throw _kWebOnly;

  @override
  Future<void> register(String email, String password) async => throw _kWebOnly;

  /// [token] là chuỗi `Cookie` của phiên web. Không có refresh: cookie chết
  /// thì [fetchAccount] báo 401 và app nhắc đăng nhập lại.
  @override
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) {
    authToken = token.isEmpty ? null : token;
    this.refreshToken = null;
    this.userId = userId.isEmpty ? null : userId;
  }

  /// Trang SSR nào cũng nhúng `CurrentMember` khi cookie còn sống — tải trang
  /// chủ (nhẹ nhất) để xác nhận phiên và lấy hồ sơ.
  @override
  Future<AppUser> fetchAccount() async {
    final html = await get(_site.homePath, const {}) as String;
    final member = _account.member(_parse.extractInitialData(html));
    if (Json.text(member['id']).isEmpty) {
      throw const ApiException(
        'Chưa đăng nhập Truyện Đọc Việt (hoặc phiên đã hết) — đăng nhập lại.',
        statusCode: 401,
      );
    }
    return _map.user(member);
  }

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

  // ------------------------------------------------------------- Tiện ích

  /// Filter API và chapters nằm `Results` ở các vị trí khác nhau (filter bọc
  /// trong `Data`, search/chapters thẳng) — gom về một đường.
  static List<dynamic> _results(dynamic body) {
    if (body is! Map) return const [];
    if (body['Results'] is List) return body['Results'] as List;
    final data = body['Data'];
    if (data is Map && data['Results'] is List) return data['Results'] as List;
    return const [];
  }

  static String _sort(SortOption sort) => switch (sort) {
    SortOption.mostRead => 'topviews',
    _ => 'newest',
  };
}
