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
import 'mtruyen_mapper.dart';
import 'mtruyen_parser.dart';
import 'mtruyen_site.dart';

/// Nguồn `mtruyen.net` — site Next.js/tRPC render phía server (không phải
/// Madara). Danh sách/chi tiết/chương cào HTML; danh sách chương đầy đủ lấy qua
/// endpoint tRPC `chapter.listByStory` (cần `storyId` số học, mỗi lần ≤200
/// chương).
const NovelSource kMtruyenSource = NovelSource(
  id: 'mtruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'MTruyen',
  host: 'mtruyen.net',
  description: 'Truyện chữ tiếng Việt (Next.js)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    register: false,
    ranking: false, // không có bảng xếp hạng thật
    statusFilter: true, // /tat-ca?status={ongoing|completed}
    categoryFilter: true, // /the-loai/{slug}
    search: true, // /tim-kiem?q=...
    readingSync: false,
  ),
  build: _buildMtruyen,
);

NovelBackend _buildMtruyen() => MtruyenBackend(site: kMtruyenSite);

class MtruyenBackend extends NovelBackend with SourceHttp {
  MtruyenBackend({required MtruyenSite site, http.Client? client})
    : _site = site,
      _parse = const MtruyenParser(),
      _map = MtruyenMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  final MtruyenSite _site;
  final MtruyenParser _parse;
  final MtruyenMapper _map;

  /// Nhớ `storyId` số học theo slug truyện — lấy được từ trang chi tiết, cần
  /// cho endpoint danh sách chương; tránh tải lại chi tiết mỗi lần liệt kê.
  final Map<String, int> _storyIdBySlug = {};

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'MTruyen';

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
    return utf8.decode(res.bodyBytes, allowMalformed: true);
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
        : _site.listPath();
    final html =
        await get(path, {
              'sort': _site.sortParam(filter.sort),
              if (page > 1) 'page': page,
              if (filter.status == StatusFilter.completed)
                'status': 'completed',
            })
            as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html =
        await get('tim-kiem', {'q': q, if (page > 1) 'page': page}) as String;
    return _map.stories(_parse.stories(html));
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
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final data = _parse.story(html, id: id);
    // Trang lạ (soft 404) trả HTML hợp lệ nhưng không có tên -> báo lỗi.
    if (data['name']?.toString().isEmpty ?? true) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    _storyIdBySlug[id] = Json.integer(data['storyId']);
    return _map.story(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final items = await _chapterItems(bookId, page);
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final items = await _chapterItems(bookId, 1);
    return _map.chapterNavs(items).where((e) => e.id.isNotEmpty).toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  /// Lấy một trang chương theo thứ tự tăng dần từ endpoint tRPC. Cần `storyId`
  /// số học — tải trang chi tiết một lần nếu chưa có.
  Future<List<JsonMap>> _chapterItems(String bookId, int page) async {
    final storyId = await _storyIdFor(bookId);
    if (storyId == 0) return const [];
    final data = await get(_site.chapterListPath(storyId, page), const {});
    final items = _trpcItems(data);
    return [
      for (final e in items)
        if (e is Map)
          {
            'id': _chapterId(bookId, e['slug']),
            'name': e['title']?.toString() ?? '',
            'index': e['chapterNumber'] ?? e['index'],
          },
    ];
  }

  /// `{slug}/chuong-{n}` — id chương đúng đường dẫn để mở nội dung.
  String _chapterId(String bookId, dynamic chapterSlug) {
    final slug = chapterSlug?.toString() ?? '';
    final n = RegExp(r'chuong-(\d+)').firstMatch(slug)?.group(1) ?? '';
    return '$bookId/chuong-$n';
  }

  Future<int> _storyIdFor(String bookId) async {
    final cached = _storyIdBySlug[bookId];
    if (cached != null && cached != 0) return cached;
    final html = await get(_site.bookPath(bookId), const {}) as String;
    final sid = Json.integer(_parse.story(html, id: bookId)['storyId']);
    _storyIdBySlug[bookId] = sid;
    return sid;
  }

  /// Bóc mảng `items` khỏi envelope tRPC `{result:{data:{json:{items:[...]}}}}`.
  List<dynamic> _trpcItems(dynamic data) {
    if (data is! Map) return const [];
    final result = data['result'];
    if (result is! Map) return const [];
    final jsonNode = result['data'];
    if (jsonNode is! Map) return const [];
    final body = jsonNode['json'];
    if (body is! Map) return const [];
    final items = body['items'];
    return items is List ? items : const [];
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
