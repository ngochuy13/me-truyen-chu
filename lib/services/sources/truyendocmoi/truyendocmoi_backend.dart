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
import 'truyendocmoi_mapper.dart';
import 'truyendocmoi_parser.dart';
import 'truyendocmoi_site.dart';

/// Nguồn **TruyenDocMoi** (`truyendocmoi.com`) — WordPress + theme riêng
/// `sottheme`, render server thuần, tự cào HTML. Trang chi tiết chứa **toàn bộ**
/// danh sách chương (không phân trang chương).
const NovelSource kTruyenDocMoiSource = NovelSource(
  id: 'truyendocmoi', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'TruyenDocMoi',
  host: 'truyendocmoi.com',
  description: 'Truyện chữ tiếng Việt (WordPress)',
  capabilities: SourceCapabilities(
    // Lướt = trang chủ (không phân trang); lọc thể loại qua `/the-loai/`.
    sorts: [SortOption.latest],
    categoryFilter: true,
    // Không BXH; không tài khoản; tìm kiếm không probe.
    statusFilter: false,
    ranking: false,
    register: false,
    readingSync: false,
  ),
  build: _buildTruyenDocMoi,
);

NovelBackend _buildTruyenDocMoi() =>
    TruyenDocMoiBackend(site: kTruyenDocMoiSite);

/// Client `truyendocmoi.com` — [unwrap] trả HTML thô, parser bóc ra.
class TruyenDocMoiBackend extends NovelBackend with SourceHttp {
  TruyenDocMoiBackend({required this.site, http.Client? client})
    : _map = const TruyenDocMoiMapper(),
      httpClient = client ?? http.Client();

  final TruyenDocMoiSite site;
  final TruyenDocMoiParser _parse = const TruyenDocMoiParser();
  final TruyenDocMoiMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenDocMoi';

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
    // Lọc thể loại -> trang `/the-loai/` (phân trang WP).
    if (filter.category.id.isNotEmpty) {
      return _stories(site.categoryPath(filter.category.id, page));
    }
    // Lướt chung -> trang chủ (không phân trang; mọi page trả cùng trang).
    return _stories(site.listPath());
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
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async =>
      const [];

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

  /// Danh sách chương **đầy đủ** nằm ngay trong trang chi tiết — mọi page trả
  /// cùng trang.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    return _map.chapters(_parse.chapters(html));
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final html = await get(site.bookPath(bookId), const {}) as String;
    final seen = <String>{};
    final nav = <ChapterNavItem>[];
    for (final c in _map.chapters(_parse.chapters(html))) {
      if (seen.add(c.id)) nav.add(ChapterNavItem.fromChapter(c));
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
