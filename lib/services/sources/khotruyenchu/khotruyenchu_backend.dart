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
import 'khotruyenchu_mapper.dart';
import 'khotruyenchu_parser.dart';
import 'khotruyenchu_site.dart';

/// Nguồn **Kho Truyện Chữ** (`khotruyenchu.fun`) — nhóm dịch truyện Qidian.
/// Chương + nội dung qua REST API WordPress, bìa/tác giả cào từ HTML.
const NovelSource kKhoTruyenChuSource = NovelSource(
  id: 'khotruyenchu', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Kho Truyện Chữ',
  host: 'khotruyenchu.fun',
  description: 'Truyện Qidian dịch (WordPress)',
  capabilities: SourceCapabilities(
    // Cả kho vài chục bộ, trang chủ chỉ có khối "mới cập nhật".
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false, // site không ghi trạng thái
    categoryFilter: false, // thể loại là trang tĩnh, không có API lọc
    search: true, // bo_truyen?search=
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => KhoTruyenChuBackend(site: kKhoTruyenChuSite);

class KhoTruyenChuBackend extends NovelBackend with SourceHttp {
  KhoTruyenChuBackend({required this.site, http.Client? client})
    : httpClient = client ?? http.Client();

  final KhoTruyenChuSite site;
  final KhoTruyenChuParser _parse = const KhoTruyenChuParser();
  final KhoTruyenChuMapper _map = const KhoTruyenChuMapper();

  /// Term theo slug (id số + số chương) — chương nào cũng cần id số của truyện.
  final Map<String, JsonMap> _terms = {};

  /// `slug -> bìa` từ trang chủ; API không trả bìa.
  final Map<String, String> _covers = {};

  /// Số chương (vị trí trong mục lục) theo id — post lẻ không biết mình đứng
  /// thứ mấy, mà số trong tiêu đề có khi gõ nhầm.
  final Map<String, int> _indexById = {};

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'KhoTruyenChu';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'application/json,text/html;q=0.9,*/*;q=0.8',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
  };

  /// `wp-json` trả JSON, trang thường trả HTML thô.
  @override
  Future<dynamic> unwrap(http.Response res) async {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    return await decodeBody(res) ??
        utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  // ---------------------------------------------------------------- Truyện

  /// Một lượt là cả kho: khối "mới cập nhật" lên đầu, rồi các bộ còn lại.
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    if (page > 1) return const [];
    final [home, terms] = await Future.wait<dynamic>([
      get('', const {}),
      get(KhoTruyenChuSite.termsPath, site.allTermsQuery()),
    ]);
    _covers.addAll(_parse.covers(home as String));
    _remember(Json.objects(terms));
    final latest = [
      for (final s in _parse.latest(home))
        {...s, 'total': Json.integer(_terms[s['id']]?['count'])},
    ];
    final shown = {for (final s in latest) s['id']};
    return _map.stories([
      ...latest,
      for (final t in Json.objects(terms))
        if (!shown.contains(t['slug'])) _storyOf(t),
    ]);
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty || page > 1) return const [];
    final terms = Json.objects(
      await get(KhoTruyenChuSite.termsPath, site.searchTermsQuery(q)),
    );
    _remember(terms);
    if (_covers.isEmpty) _covers.addAll(_parse.covers(await get('', const {})));
    return _map.stories([for (final t in terms) _storyOf(t)]);
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final [html, term] = await Future.wait<dynamic>([
      get(site.bookPath(id), const {}),
      _term(id),
    ]);
    if (term == null) throw const ApiException('Không tìm thấy truyện.');
    final page = _parse.detail(html as String);
    return _map.story({
      ..._storyOf(term as JsonMap),
      'author': page['author'],
      'genres': page['genres'],
      if (Json.text(page['cover']).isNotEmpty) 'cover': page['cover'],
    });
  }

  JsonMap _storyOf(JsonMap term) =>
      _parse.storyFromTerm(term, cover: _covers[Json.text(term['slug'])] ?? '');

  void _remember(List<JsonMap> terms) {
    for (final t in terms) {
      _terms[Json.text(t['slug'])] = t;
    }
  }

  Future<JsonMap?> _term(String slug) async {
    final cached = _terms[slug];
    if (cached != null) return cached;
    final found = Json.objects(
      await get(KhoTruyenChuSite.termsPath, site.termBySlugQuery(slug)),
    );
    _remember(found);
    return _terms[slug];
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async =>
      _map.chapters(await _chapterPage(bookId, page));

  /// Đủ mục lục: số trang suy từ `count` của term, gọi song song.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final term = await _term(bookId);
    final pages = _pageCount(term);
    final all = await Future.wait([
      for (var p = 1; p <= pages; p++) _chapterPage(bookId, p),
    ]);
    return _map.chapterNavs(all.expand((e) => e).toList());
  }

  /// WordPress trả 400 khi xin quá trang cuối — tự chặn trước bằng `count`.
  Future<List<JsonMap>> _chapterPage(String bookId, int page) async {
    final term = await _term(bookId);
    if (term == null) throw const ApiException('Không tìm thấy truyện.');
    if (page > _pageCount(term)) return const [];
    final posts = Json.objects(
      await get(
        KhoTruyenChuSite.postsPath,
        site.chaptersQuery(Json.integer(term['id']), page),
      ),
    );
    final offset = (page - 1) * KhoTruyenChuSite.pageSize;
    final chapters = [
      for (final (i, post) in posts.indexed)
        _parse.chapterFromPost(post, bookId: bookId, position: offset + i + 1),
    ];
    for (final c in chapters) {
      _indexById[Json.text(c['id'])] = Json.integer(c['index']);
    }
    return chapters;
  }

  static int _pageCount(JsonMap? term) =>
      (Json.integer(term?['count']) / KhoTruyenChuSite.pageSize).ceil();

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final slug = id.split('/').last;
    final posts = Json.objects(
      await get(KhoTruyenChuSite.postsPath, site.chapterBySlugQuery(slug)),
    );
    final data = posts.isEmpty
        ? null
        : _parse.chapterContent(posts.first, id: id, index: _indexById[id]);
    if (data == null || (data['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  // ------------------------------------------------------- Không hỗ trợ

  static const _kNoAccount = ApiException(
    'Nguồn này không có tài khoản — đọc trực tiếp thôi.',
  );

  @override
  Future<List<Category>> fetchCategories() async => const [];
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async => const [];
  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];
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
