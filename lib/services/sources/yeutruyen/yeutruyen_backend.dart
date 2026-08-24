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
import 'yeutruyen_mapper.dart';
import 'yeutruyen_parser.dart';
import 'yeutruyen_site.dart';

/// Nguồn `yeutruyen.me` — WordPress theme **UIkit tự chế** (không phải Madara),
/// render HTML phía server, không có API đọc. [unwrap] trả HTML thô; mỗi hàm tự
/// cào phần mình cần qua [YeuTruyenParser] rồi mới đưa qua mapper.
const NovelSource kYeuTruyenSource = NovelSource(
  id: 'yeutruyen', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Yêu Truyện',
  host: 'yeutruyen.me',
  description: 'Truyện chữ tiếng Việt (UIkit)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    register: false,
    ranking: false, // chỉ có cổng "đọc nhiều", không có BXH thật
    // Có trang `/the-loai/{slug}/` liệt kê đầy đủ — bật lọc thể loại.
    statusFilter: false, // trang "full" là một thể loại tĩnh, không có BXH đang ra
    readingSync: false, // không có tài khoản -> "Đang đọc" lưu cục bộ
  ),
  build: _build,
);

NovelBackend _build() => YeuTruyenBackend(site: kYeuTruyenSite);

/// Client `yeutruyen.me`. [unwrap] trả HTML thô, decode UTF-8 từ `bodyBytes`.
class YeuTruyenBackend extends NovelBackend with SourceHttp {
  YeuTruyenBackend({required YeuTruyenSite site, http.Client? client})
    : _site = site,
      _parse = YeuTruyenParser(site),
      httpClient = client ?? http.Client();

  final YeuTruyenSite _site;
  final YeuTruyenParser _parse;
  final YeuTruyenMapper _map = const YeuTruyenMapper();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [_site.baseUrl];
  @override
  String get logName => 'YeuTruyen';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    // Trang chặn client không giống trình duyệt.
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
  };

  /// Trả HTML thô. Bắt buộc decode UTF-8 từ `bodyBytes` — `res.body` đoán sai
  /// bảng mã là vỡ hết dấu tiếng Việt.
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
    final category = filter.category.id;
    final path = category.isNotEmpty
        ? _site.genrePath(category, page)
        : _site.listPath(filter.sort, page);
    return _stories(path);
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    // Tìm kiếm WordPress — cần `post_type=post` để ra truyện (không phải bài).
    final path = page > 1 ? 'page/$page/' : '';
    final html = await get(path, {
      's': q,
      'post_type': 'post',
    }) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(_site.bookPath(id), const {}) as String;
    final data = _parse.story(html, fallbackId: id);
    if (data['name'].toString().isEmpty) {
      // URL truyện sai trả trang khác hợp lệ (soft 404) — tự chặn ở đây.
      throw const ApiException('Không tìm thấy truyện này.');
    }
    return _map.story(data);
  }

  /// Site không map tác giả (`authorId` rỗng) nên UI không gọi tới
  /// `fetchStoriesByAuthor` — để mặc định rỗng của `NovelBackend`, dải
  /// "Cùng tác giả" tự ẩn.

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

  /// Site liệt kê **toàn bộ** chương ngay trên trang chi tiết (`div.list`),
  /// không có endpoint riêng — cào trang chi tiết là lấy đủ danh sách.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html = await get(_site.bookPath(bookId), const {}) as String;
    return _map.chapters(_parse.chapters(html, storyId: bookId));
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

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html = await get(_site.chapterPath(id), const {}) as String;
    // Id chương mang sẵn id truyện (`{bookId}/chuong-{n}`).
    final storyId = id.split('/').first;
    final data = _parse.chapterContent(html, storyId: storyId)..['id'] = id;
    if (data['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Site đọc chay: không đăng nhập, không lưu tiến độ. Cờ trong
  // `SourceCapabilities` đã ẩn hết mấy màn này, nên phần dưới chỉ là hợp đồng.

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
