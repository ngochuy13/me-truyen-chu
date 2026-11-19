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
import '../../source/source_http.dart';
import 'madara_mapper.dart';
import 'madara_parser.dart';
import 'madara_site.dart';

/// Client dùng chung cho **mọi nguồn WordPress theme Madara** — [unwrap] trả
/// HTML thô, parser bóc ra. Cấu hình riêng từng site nằm trong [site].
///
/// ⚠️ **Danh sách chương của Madara là AJAX**: trang chi tiết chỉ có
/// `div#manga-chapters-holder` rỗng, phải `POST` form rỗng tới
/// `/{slug}/ajax/chapters/?t=1` (→2089 chương/1 lần). `SourceHttp.post` gửi body
/// JSON nên không dùng được — backend này gửi `POST` form qua [_postForm].
class MadaraBackend extends NovelBackend with SourceHttp {
  MadaraBackend({required this.site, http.Client? client})
    : _map = MadaraMapper(baseUrl: site.baseUrl),
      httpClient = client ?? http.Client();

  final MadaraSite site;
  final MadaraParser _parse = const MadaraParser();
  final MadaraMapper _map;

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'Madara';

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

  /// POST form rỗng tới endpoint AJAX — dùng cho danh sách chương Madara.
  Future<String> _postForm(Uri uri) async {
    final res = await httpClient.post(
      uri,
      headers: headers(auth: false, json: false),
    );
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
    // Madara genre page lấy qua đường `/the-loai/{slug}/page/{n}/`.
    final html = await get(_genreListPath(filter, page), const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  String _genreListPath(StoryFilter filter, int page) {
    if (filter.category.id.isEmpty) {
      // Trang chủ — không có phân trang đáng tin; lấy trang 1.
      return page > 1 ? '?__noop=$page' : '';
    }
    final base = site.genrePath(filter.category.id);
    return page > 1 ? '$base?page=$page' : base;
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final path = site.searchNeedsPostType
        ? '?s=${Uri.encodeQueryComponent(q)}&post_type=wp-manga'
        : '?s=${Uri.encodeQueryComponent(q)}';
    final html = await get(path, const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(site.pathOf(id), const {}) as String;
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
    final html = await get(site.authorPath(authorId), const {}) as String;
    return _map.stories(_parse.stories(html));
  }

  // --------------------------------------------------------------- Chương

  /// Id chương là `{bookId}/chuong-N[-slug]` — dùng nguyên phần đường dẫn làm
  /// URL, vì một số nguồn Madara nối hậu tố tiêu đề sau số (`chuong-513-tieu-de/`).
  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final parts = id.split('/');
    final slug = parts.first;
    final chapter = parts.length > 1 ? parts[1] : '';
    if (chapter.isEmpty) throw const ApiException('Sai định dạng id chương.');
    final html = await get('${site.pathOf(slug)}$chapter/', const {}) as String;
    final json = _parse.chapterContent(html, storyId: slug)
      ..['id'] = id
      ..['index'] = MadaraParser.chapterIndex(chapter);
    if (json['paragraphs'].isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(json, fallbackId: id);
  }

  /// Danh sách chương — gọi AJAX `POST /{slug}/ajax/chapters/?t=1`.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final path = site.ajaxChaptersPath(bookId, page);
    final html = await _postForm(Uri.parse('${site.baseUrl}/$path'));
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
}
