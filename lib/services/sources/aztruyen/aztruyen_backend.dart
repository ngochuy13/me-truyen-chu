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
import 'aztruyen_list_parser.dart';
import 'aztruyen_mapper.dart';
import 'aztruyen_parser.dart';
import 'aztruyen_site.dart';

/// Nguồn **AzTruyen** (`aztruyen.top`) — kho sáng tác / fanfiction / truyện
/// edit tự đăng (id số kiểu Wattpad), render server thuần, tự cào HTML. Trang
/// chi tiết chứa **toàn bộ** danh sách chương (không phân trang chương).
const NovelSource kAzTruyenSource = NovelSource(
  id: 'aztruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'AzTruyen',
  host: 'aztruyen.top',
  description: 'Sáng tác, fanfiction, đam mỹ tự đăng',
  capabilities: SourceCapabilities(
    // Thể loại có "Truyện mới" (`?filter=new`) và "Truyện hot" (mặc định);
    // lướt chung chỉ có hai dải trang chủ tương ứng, không phân trang.
    sorts: [SortOption.latest, SortOption.mostRead],
    categoryFilter: true,
    statusFilter: false,
    ranking: false, // "Truyện hot" đã dùng làm kiểu sắp xếp, không có BXH thật
    register: false,
    readingSync: false,
  ),
  build: _buildAzTruyen,
);

NovelBackend _buildAzTruyen() => AzTruyenBackend(site: kAzTruyenSite);

/// Client `aztruyen.top` — [unwrap] trả HTML thô, parser bóc ra.
class AzTruyenBackend extends NovelBackend with SourceHttp {
  AzTruyenBackend({required this.site, http.Client? client})
    : _map = const AzTruyenMapper(),
      httpClient = client ?? http.Client();

  final AzTruyenSite site;
  final AzTruyenListParser _list = const AzTruyenListParser();
  final AzTruyenParser _parse = const AzTruyenParser();
  final AzTruyenMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'AzTruyen';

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
    final latest = filter.sort != SortOption.mostRead;
    // Lọc thể loại -> `/the-loai/{slug}/`, phân trang thật.
    if (filter.category.id.isNotEmpty) {
      final path = site.categoryPath(filter.category.id, page, newest: latest);
      return _stories(path);
    }
    // Lướt chung -> một dải trang chủ; `?page=` bị site bỏ qua nên trang 2+
    // trả rỗng, tránh danh sách lặp vô tận.
    if (page > 1) return const [];
    final html = await get(site.homePath(), const {}) as String;
    final section = latest
        ? AzTruyenSite.latestSection
        : AzTruyenSite.hotSection;
    return _map.stories(_list.homeSection(html, section));
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final json = _parse.story(await _page(site.bookPath(id)), id: id);
    if (json['name'].toString().isEmpty) {
      throw const ApiException('Không tìm thấy truyện.');
    }
    return _map.story(json);
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories(site.searchPath(q, page));
  }

  /// Trang tác giả liệt kê hết một lượt — trang 2+ trả rỗng (site trả 500).
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    if (authorId.isEmpty || page > 1) return const [];
    return _stories(site.authorPath(authorId));
  }

  @override
  Future<List<Category>> fetchCategories() async {
    // Menu thể loại có trên mọi trang — lấy từ trang chủ.
    return _map.categories(_list.categories(await _page(site.homePath())));
  }

  Future<List<Story>> _stories(String path) async =>
      _map.stories(_list.stories(await _page(path)));

  Future<String> _page(String path) async =>
      await get(path, const {}) as String;

  // --------------------------------------------------------------- Chương

  /// Danh sách chương **đầy đủ** nằm ngay trong trang chi tiết — trang 1 trả
  /// hết, trang 2+ rỗng để màn chi tiết / tải EPUB dừng mà khỏi tải lại.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    if (page > 1) return const [];
    return _map.chapters(_parse.chapters(await _page(site.bookPath(bookId))));
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final seen = <String>{};
    return [
      for (final c in await fetchChapters(bookId))
        if (seen.add(c.id)) ChapterNavItem.fromChapter(c),
    ];
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final json = _parse.chapterContent(
      await _page(site.chapterPath(id)),
      id: id,
    );
    if (json['paragraphs'].isEmpty) {
      throw ApiException(
        json['has_images'] == true
            ? 'Chương này chỉ có hình ảnh — app chưa hiển thị được.'
            : 'Không đọc được nội dung chương.',
      );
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
