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
import '../../source/source_mapper.dart';
import 'truyendichfull_mapper.dart';

/// Node/REST. Response bọc theo tên tài nguyên (`{stories}`, `{story}`,
/// `{chapters}`, `{chapter}`, `{genres}`), id là UUID, không cần đăng nhập để
/// đọc. Nội dung chương là HTML thuần.
///
/// TODO(BE): chưa có tên miền dự phòng đã kiểm chứng — một host như hiện tại.
const String _kBaseUrl = 'https://api.truyendichfull.site';

/// Nguồn `truyendichfull.site` (API `api.truyendichfull.site`).
const NovelSource kTruyenDichFullSource = NovelSource(
  id: 'truyendichfull', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Dịch Full',
  host: 'api.truyendichfull.site',
  description: 'Truyện dịch tiếng Việt',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest, SortOption.newest, SortOption.mostRead],
    ranking: false, // chỉ có sắp xếp theo lượt xem, không có BXH thật
    // Có đăng nhập/đăng ký (JWT) -> `register` để mặc định (true). Nhưng
    // server KHÔNG có API tiến độ đọc nên "Đang đọc" lưu cục bộ.
    readingSync: false,
  ),
  // Tài khoản tạo bằng Google chỉ đăng nhập được qua luồng OAuth redirect:
  // `/api/auth/google` -> Google -> redirect về `truyendichfull.site?token=...`.
  googleAuth: GoogleAuthConfig(
    authUrl: '$_kBaseUrl/api/auth/google',
    successHost: 'truyendichfull.site',
  ),
  build: TruyenDichFullBackend.new,
);

/// Client `api.truyendichfull.site`. Endpoint đọc đều public, envelope bọc theo
/// tên tài nguyên -> [unwrap] trả nguyên body, mỗi hàm tự lấy khoá của mình.
class TruyenDichFullBackend extends NovelBackend with SourceHttp {
  TruyenDichFullBackend({http.Client? client})
    : httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => const [_kBaseUrl];
  @override
  String get logName => 'TruyenDichFull';

  final SourceMapper _map = const TruyenDichFullMapper();

  static const int _pageSize = 20;

  /// Đủ lớn để lấy trọn danh sách chương trong một lần (cho select-list).
  static const int _allChapters = 5000;

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'application/json',
    // Site sau Cloudflare — gửi UA trình duyệt cho chắc không bị chặn.
    'user-agent':
        'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148',
    if (json) 'content-type': 'application/json',
    // Token là JWT Bearer (hạn ~7 ngày).
    if (auth && authToken != null) 'authorization': 'Bearer $authToken',
  };

  @override
  Future<dynamic> unwrap(http.Response res) async {
    final body = await decodeBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final message = body is Map && body['error'] is Map
          ? body['error']['message']?.toString()
          : null;
      throw ApiException(
        message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    return body;
  }

  /// Lấy một khoá trong envelope (vd `stories`, `story`, `chapters`).
  static dynamic _field(dynamic body, String key) =>
      body is Map ? body[key] : null;

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'sortBy': _kSorts[filter.sort]!,
      'page': page,
      'limit': _pageSize,
    };
    final status = _statusValue(filter.status);
    if (status != null) query['status'] = status;
    if (filter.category.id.isNotEmpty) query['genreId'] = filter.category.id;
    final body = await get('api/stories', query);
    return _map.stories(_field(body, 'stories'));
  }

  String? _statusValue(StatusFilter s) => switch (s) {
    StatusFilter.all => null,
    StatusFilter.updating => 'ONGOING',
    StatusFilter.completed => 'COMPLETED',
  };

  /// `sortBy` nguồn hiểu — `latest` khớp trang chủ truyendichfull.site.
  /// Giá trị lạ bị server bỏ qua (rơi về `newest`) nên chỉ khai ba cái thật.
  static const Map<SortOption, String> _kSorts = {
    SortOption.latest: 'latest',
    SortOption.newest: 'newest',
    SortOption.mostRead: 'views',
  };

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final body = await get('api/stories', {
      'search': q,
      'page': page,
      'limit': _pageSize,
    });
    return _map.stories(_field(body, 'stories'));
  }

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async {
    // Nguồn không có BXH thật (capability ranking=false); chỉ còn xếp theo view.
    final body = await get('api/stories', {
      'sortBy': 'views',
      'page': page,
      'limit': _pageSize,
    });
    return _map.stories(_field(body, 'stories'));
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final body = await get('api/stories/$id', const {});
    return _map.story(_field(body, 'story') as JsonMap);
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final body = await get('api/genres', const {});
    return _map.categories(_field(body, 'genres'));
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final body = await get('api/stories/$bookId/chapters', {
      'page': page,
      'limit': _pageSize,
    });
    return _map.chapters(_field(body, 'chapters'));
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final body = await get('api/stories/$bookId/chapters', {
      'limit': _allChapters,
    });
    final items = _map
        .chapterNavs(_field(body, 'chapters'))
        .where((e) => e.id.isNotEmpty)
        .toList();
    items.sort((a, b) => a.number.compareTo(b.number));
    return items;
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    // `auth: true` -> đã đăng nhập thì mở được chương đã mua (nếu có). Chưa
    // đăng nhập thì header token tự bị bỏ, không ảnh hưởng.
    final body = await get('api/chapters/$id', const {}, auth: true);
    return _map.chapterContent(
      _field(body, 'chapter') as JsonMap,
      fallbackId: id,
    );
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Có đăng nhập/đăng ký (JWT). Server không có API tiến độ đọc nên "Đang đọc"
  // do facade lưu cục bộ (readingSync=false) — các hàm reading dưới không bị gọi.

  @override
  Future<void> login(String email, String password) async {
    final body = await post('api/auth/login', {
      'email': email.trim(),
      'password': password,
    });
    _applySession(body);
  }

  @override
  Future<void> register(String email, String password) async {
    final body = await post('api/auth/register', {
      // API bắt buộc username; suy từ phần trước @ của email.
      'username': _usernameFromEmail(email),
      'email': email.trim(),
      'password': password,
    });
    _applySession(body);
  }

  /// Login/register trả `{token, user:{id,...}}`.
  void _applySession(dynamic body) {
    final map = body is Map ? body : const {};
    final token = Json.text(map['token']);
    if (token.isEmpty) throw const ApiException('Đăng nhập thất bại.');
    authToken = token;
    userId = map['user'] is Map ? Json.text((map['user'] as Map)['id']) : null;
  }

  static String _usernameFromEmail(String email) {
    final base = email
        .split('@')
        .first
        .replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
    return base.isEmpty ? 'user${email.hashCode.abs()}' : base;
  }

  @override
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) {
    authToken = token;
    this.refreshToken = refreshToken;
    this.userId = userId;
  }

  @override
  Future<AppUser> fetchAccount() async {
    final body = await get('api/auth/me', const {}, auth: true);
    final user = _field(body, 'user') ?? body;
    return _map.user(user as JsonMap);
  }

  @override
  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) async {
    // Server không có API tiến độ đọc — facade đã lo lưu cục bộ.
  }

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async => const [];

  @override
  Future<Reading?> fetchBookProgress(String bookId) async => null;

  @override
  void dispose() => httpClient.close();
}
