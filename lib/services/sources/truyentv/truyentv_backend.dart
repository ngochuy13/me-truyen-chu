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
import 'truyentv_mapper.dart';
import 'truyentv_parser.dart';
import 'truyentv_site.dart';

/// Nguồn `tvtruyen.vip` (TruyenTV — brand truyentv, `truyentv.com` 301 sang
/// đây). Site render HTML phía server; chỉ riêng `/chapter-list` trả JSON.
const NovelSource kTruyenTvSource = NovelSource(
  id: 'tvtruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'TruyenTV',
  host: 'tvtruyen.vip',
  description: 'Truyện chữ tiếng Việt',
  capabilities: SourceCapabilities(
    // Site có hai cổng xếp hàng (mới cập nhật, hot) — không có BXH thật.
    sorts: [SortOption.latest, SortOption.mostRead],
    register: false,
    ranking: false, // "Hot" đã dùng làm kiểu sắp xếp
    statusFilter: false, // có trang "full" nhưng không có trang "đang ra"
    readingSync: false, // không có tài khoản -> "Đang đọc" lưu cục bộ
  ),
  build: _buildTruyenTv,
);

NovelBackend _buildTruyenTv() => TruyenTvBackend(site: kTruyenTvSite);

/// Client `tvtruyen.vip`. [unwrap] trả HTML thô, riêng `/chapter-list` là JSON —
/// bóc bằng [SourceHttp.decodeBody] trước, HTML thì trả nguyên.
class TruyenTvBackend extends NovelBackend with SourceHttp {
  TruyenTvBackend({required TruyenTvSite site, http.Client? client})
    : _site = site,
      _parse = TruyenTvParser(site),
      httpClient = client ?? http.Client();

  final TruyenTvSite _site;
  final TruyenTvParser _parse;
  final TruyenTvMapper _map = const TruyenTvMapper();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'TruyenTV';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml,application/json',
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
  };

  /// `/chapter-list` trả JSON `{data:[...]}`, mọi trang khác là HTML. Thử JSON
  /// trước, rớt thì trả HTML thô — decode UTF-8 từ bodyBytes để không vỡ dấu.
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
    // Chọn thể loại thì đi trang thể loại; không thì trang theo kiểu sắp xếp.
    final category = filter.category.id;
    final path = category.isNotEmpty
        ? _site.genrePath(category)
        : _site.listPath(filter.sort);
    return _stories(path, {'page': page});
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories('tim-kiem', {
      'tukhoa': q,
      'page': page,
    });
  }

  Future<List<Story>> _stories(
    String path,
    Map<String, dynamic> query,
  ) async {
    final html = await get(path, query) as String;
    return _map.stories(_parse.stories(html));
  }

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

  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get('', const {}) as String;
    return _map.categories(_parse.categories(html));
  }

  // --------------------------------------------------------------- Chương

  /// `/chapter-list?comic_slug=` trả **toàn bộ** chương trong một lần (JSON).
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final items = await _chapterList(bookId);
    items.sort((a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])));
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final items = await _chapterList(bookId);
    return _map
        .chapterNavs(items)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  /// Đọc `/chapter-list` và đặt lại khoá id/index/name cho mapper.
  Future<List<JsonMap>> _chapterList(String bookId) async {
    final data = await get('chapter-list', {'comic_slug': bookId});
    final list = data is Map ? data['data'] : null;
    if (list is! List) return const [];
    return [
      for (final e in list)
        if (e is Map)
          {
            'id': '$bookId/chuong-${e['chapter_num'] ?? e['index']}',
            'name': e['chapter_name']?.toString() ?? '',
            'index': e['chapter_num'] ?? e['index'],
          },
    ];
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
