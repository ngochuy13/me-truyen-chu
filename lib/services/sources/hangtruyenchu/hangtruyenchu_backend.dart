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
import 'hangtruyenchu_mapper.dart';
import 'hangtruyenchu_parser.dart';
import 'hangtruyenchu_site.dart';

/// Nguồn `hangtruyenchu.com` (Tiệm/Hãng Truyện Chữ) — site HTML thuần.
const NovelSource kHangTruyenChuSource = NovelSource(
  id: 'hangtruyenchu', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Tiệm Truyện Chữ',
  host: 'hangtruyenchu.com',
  description: 'Truyện chữ tiếng Việt (Convert/Dịch)',
  capabilities: SourceCapabilities(
    // Site chỉ có hai cổng xếp hàng: mới cập nhật, truyện mới.
    sorts: [SortOption.latest, SortOption.newest],
    register: false,
    ranking: false,
    // /danh-sach lọc được theo trạng thái, thể loại, giới tính (nam/nữ).
    statusFilter: true,
    categoryFilter: true,
    genderFilter: true,
    readingSync: false, // không đồng bộ tiến độ -> lưu cục bộ
  ),
  build: _buildHangTruyenChu,
);

NovelBackend _buildHangTruyenChu() =>
    HangTruyenChuBackend(site: kHangTruyenChuSite);

/// Client `hangtruyenchu.com` — [unwrap] trả HTML thô, parser bóc ra.
class HangTruyenChuBackend extends NovelBackend with SourceHttp {
  HangTruyenChuBackend({required HangTruyenChuSite site, http.Client? client})
    : _site = site,
      _map = HangTruyenChuMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  final HangTruyenChuSite _site;
  final HangTruyenChuParser _parse = const HangTruyenChuParser();
  final HangTruyenChuMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'HangTruyenChu';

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
    final html = await get(_site.listPath, {
      'page': page,
      'sort': _sort(filter.sort),
      if (filter.status != StatusFilter.all)
        'status': filter.status == StatusFilter.updating ? 'ongoing' : 'full',
      if (filter.category.id.isNotEmpty) 'cat': filter.category.id,
      if (filter.sex != SexFilter.all) 'gender': _gender(filter.sex),
    });
    return _map.stories(_parse.stories(html as String));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final html = await get(_site.listPath, {'keyword': q, 'page': page});
    return _map.stories(_parse.stories(html as String));
  }

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final json = _parse.story(html, fallbackId: id);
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

  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    final html = await get(_site.authorPath(authorId), const {}) as String;
    // Trang tác giả dùng cùng khuôn `.story-item` như danh sách.
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Id chương là `{id}/{n}` — bóc id truyện để dựng URL đọc.
  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final parts = id.split('/');
    final bookId = parts.first;
    final n = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final html = await get(_site.chapterPath(bookId, n), const {}) as String;
    final json = _parse.chapterContent(html, storyId: bookId)..['id'] = id;
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  /// Trang chi tiết nhúng toàn bộ chương -> tải 1 lần cho cả list.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(_site.bookPath(bookId), const {}) as String;
    final items = _parse.chapters(html, storyId: bookId);
    return _map.chapters(items);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final chapters = await fetchChapters(bookId);
    return chapters
        .map(ChapterNavItem.fromChapter)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
  }

  // ------------------------------------------------------- Tài khoản / đọc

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

  static String _sort(SortOption sort) =>
      HangTruyenChuSite.sorts[sort] ?? HangTruyenChuSite.sorts.values.first;

  static String? _gender(SexFilter sex) => HangTruyenChuSite.genders[sex];
}
