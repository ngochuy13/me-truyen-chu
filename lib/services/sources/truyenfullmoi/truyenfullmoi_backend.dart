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
import 'truyenfullmoi_mapper.dart';
import 'truyenfullmoi_parser.dart';
import 'truyenfullmoi_site.dart';

/// Nguồn `truyenfullmoi.net` — chạy mã nguồn "truyenfull",
/// khác họ `truyenfull`/`truyenhoan` ở đúng phần đường dẫn + mấy điểm HTML
/// (xem doc [TruyenFullMoiParser]) nên backend + parser riêng.
const NovelSource kTruyenFullMoiSource = NovelSource(
  id: 'truyenfullmoi', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Full Mới',
  host: 'truyenfullmoi.net',
  description: 'Truyện full tiếng Việt',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.mostRead],
    register: false,
    ranking: false, // "Truyện Hot" đã dùng làm kiểu sắp xếp, không có BXH thật
    statusFilter: false,
    readingSync: false, // không có tài khoản -> "Đang đọc" lưu cục bộ
  ),
  build: _build,
);

NovelBackend _build() => TruyenFullMoiBackend(site: kTruyenFullMoiSite);

/// Client cho truyenfullmoi.net — [unwrap] trả HTML thô, mỗi hàm tự cào phần
/// mình cần qua [TruyenFullMoiParser] rồi đưa qua mapper.
class TruyenFullMoiBackend extends NovelBackend with SourceHttp {
  TruyenFullMoiBackend({required this.site, http.Client? client})
    : _parse = TruyenFullMoiParser(site),
      httpClient = client ?? http.Client();

  final TruyenFullMoiSite site;
  final TruyenFullMoiParser _parse;
  final TruyenFullMoiMapper _map = const TruyenFullMoiMapper();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => [site.baseUrl];
  @override
  String get logName => 'TruyenFullMoi';

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'text/html,application/xhtml+xml',
    // Trang chặn client không giống trình duyệt.
    'user-agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
  };

  /// Trả HTML thô — decode UTF-8 từ `bodyBytes`, `res.body` đoán sai bảng mã là
  /// vỡ hết dấu tiếng Việt.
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

  /// Chọn thể loại thì đi trang `/truyen-{slug}/`, không thì trang danh sách
  /// theo kiểu sắp xếp. Phân trang là đoạn đường dẫn `/trang-{n}/`.
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final category = filter.category.id;
    final base = category.isNotEmpty
        ? site.genrePath(category)
        : site.listPath(filter.sort);
    return _stories(_paged(base, page));
  }

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    return _stories('tim-kiem/', {'tukhoa': q, if (page > 1) 'page': page});
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final html = await get(site.bookPath(id), const {}) as String;
    final data = _parse.story(html, id: id);
    if (data.isEmpty) throw const ApiException('Không tìm thấy truyện này.');
    return _map.story(data);
  }

  /// Dải "Cùng tác giả" — site có sẵn trang `/tac-gia/{slug}/`.
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    // Chỉ cào trang 1 — chưa xác minh URL phân trang của trang tác giả.
    if (authorId.isEmpty || page > 1) return const [];
    return _stories('tac-gia/$authorId/');
  }

  /// Menu "Thể loại" nằm trong trang chủ — cào ra thay vì hardcode, site thêm
  /// bớt mục là app tự theo.
  @override
  Future<List<Category>> fetchCategories() async {
    final html = await get('', const {}) as String;
    return _map.categories(_parse.categories(html));
  }

  Future<List<Story>> _stories(
    String path, [
    Map<String, dynamic> query = const {},
  ]) async {
    final html = await get(path, query) as String;
    return _map.stories(_parse.stories(html));
  }

  static String _paged(String base, int page) =>
      page <= 1 ? '$base/' : '$base/trang-$page/';

  // --------------------------------------------------------------- Chương

  /// Trang truyện liệt kê chương, phân trang cùng kiểu danh sách.
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final html =
        await get(_paged(site.bookPath(bookId), page), const {}) as String;
    return _map.chapters(_parse.chapters(html));
  }

  /// Không có endpoint trả trọn danh sách chương; tải hết mọi trang chỉ để mở
  /// modal nhảy chương là quá tốn -> để trình đọc tự lùi về `next`/`previous`.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final html =
        await get(
              site.chapterPath(id.split('/').first, _chapterN(id)),
              const {},
            )
            as String;
    final data = _parse.chapterContent(html, id: id);
    if ((data['paragraphs'] as List).isEmpty) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
    return _map.chapterContent(data, fallbackId: id);
  }

  static int _chapterN(String id) {
    final m = RegExp(r'chuong-(\d+)').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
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
