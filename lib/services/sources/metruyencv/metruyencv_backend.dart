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
import 'metruyencv_mapper.dart';

/// Laravel. **Ba tên miền, một backend** — cùng CSDL, cùng bộ endpoint, đổi
/// host thoải mái. Kiểm chứng `2026-08-10`: cả ba đều trả `pagination.total`
/// = 393 cho `books?filter[state]=published`. Xem `docs/api.md`.
///
/// Xếp `ios.lonoapp.net` trước vì là host duy nhất còn trả dữ liệu sống (đã
/// xác minh 2026-08); `worker`/`backend` hiện trả 301 tự-redirect (host mất),
/// chỉ giữ lại làm dự phòng nếu chúng quay lại.
const List<String> _kBaseUrls = [
  'https://ios.lonoapp.net/api',
  'https://worker.metruyencv.com/api',
  'https://backend.metruyencv.com/api',
];

/// Nguồn `worker.metruyencv.com` (Novel Fever / MeTruyenCV — Laravel).
const NovelSource kMetruyenCvSource = NovelSource(
  id: 'lono', // giữ nguyên id cũ để không mất phiên đã lưu của người dùng
  label: 'MeTruyenCV',
  host: 'worker.metruyencv.com',
  description: 'Truyện tiếng Việt',
  capabilities: SourceCapabilities(
    register: false, // không có API đăng ký cho app
    genderFilter: true,
  ),
  build: MetruyenCvBackend.new,
);

/// Client `worker.metruyencv.com`. Envelope `{data, pagination, success,
/// status, message}`, id là số, snake_case, đăng nhập Sanctum email/mật khẩu.
class MetruyenCvBackend extends NovelBackend with SourceHttp {
  MetruyenCvBackend({http.Client? client})
    : httpClient = client ?? http.Client();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => _kBaseUrls;
  @override
  String get logName => 'MeTruyenCV';

  final MetruyenCvMapper _map = const MetruyenCvMapper();

  static const int _pageSize = 20;

  /// Không nạp kèm thì `author`/`creator`/`genres` về `null` -> thẻ mất tên tác
  /// giả và trang chi tiết mất id để dựng hai dải "Cùng tác giả" / "Cùng đăng bởi".
  static const Map<String, String> _kIncludeRelations = {
    'include': 'author,creator,genres',
  };

  /// Đã đăng nhập thì **mọi** request đều kèm token — kể cả danh sách, chi
  /// tiết, chương (các call gọi với `auth: false`) — để máy chủ luôn biết đang
  /// phục vụ tài khoản nào. [auth] giờ chỉ còn quyết định có thử làm mới token
  /// khi gặp 401 hay không (xem `SourceHttp._send`).
  ///
  /// Xét `authToken` chứ không xét `isAuthenticated`: lúc [login] gọi
  /// [fetchAccount] thì `userId` chưa có, mà call đó bắt buộc phải kèm token.
  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'application/json, text/plain, */*',
    'x-app': 'MeTruyenChu',
    'Referer': 'https://metruyencv.com/',
    if (json) 'content-type': 'application/json',
    if (authToken != null) 'authorization': 'Bearer $authToken',
  };

  @override
  Future<dynamic> unwrap(http.Response res) async {
    final body = await decodeBody(res);
    if (res.statusCode == 401) {
      throw const ApiException(
        'Phiên đăng nhập hết hạn. Đăng nhập lại.',
        statusCode: 401,
      );
    }
    final ok =
        res.statusCode >= 200 &&
        res.statusCode < 300 &&
        (body is! Map || body['success'] != false);
    if (!ok) {
      final message = body is Map ? body['message']?.toString() : null;
      throw ApiException(
        message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    return body is Map ? body['data'] : body;
  }

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'limit': _pageSize,
      'page': page,
      'sort': _kSorts[filter.sort]!,
      // App gốc luôn lọc truyện đã xuất bản. Thiếu nó -> danh sách lòi cả
      // truyện nháp/ẩn nên không khớp với app chính thức (đã đối chiếu API
      // thật: bỏ đúng mấy truyện chưa xuất bản là hai danh sách trùng khít).
      'filter[state]': 'published',
    };
    final status = _statusValue(filter.status);
    if (status != null) query['filter[status]'] = status;
    if (filter.category.id.isNotEmpty) {
      query['filter[genres.id]'] = filter.category.id;
    }
    // Lọc giới (nam/nữ). Yêu cầu limit là bội số của 5 (đã dùng 20).
    if (filter.sex.value != null) query['filter[gender]'] = filter.sex.value;
    final data = await get('books', query);
    return _map.stories(data);
  }

  int? _statusValue(StatusFilter s) => switch (s) {
    StatusFilter.all => null,
    StatusFilter.updating => 1,
    StatusFilter.completed => 2,
  };

  /// Khoá `sort` của backend (lấy từ `/books/options`, xem `docs/api.md` 1d.1).
  static const Map<SortOption, String> _kSorts = {
    SortOption.latest: '-new_chap_at',
    SortOption.newest: '-published_at',
    SortOption.mostRead: '-view_count',
    SortOption.weeklyRead: '-meta.view_week',
    SortOption.topRated: '-review_score',
    SortOption.mostCommented: '-comment_count',
  };

  /// ⚠️ **Không** dùng `books/search`: endpoint đó đọc index tìm kiếm của host
  /// cũ nên rụng gần hết kết quả (`keyword=tu tien` -> `data: []` dù
  /// `total: 10`) và ép `limit=10`. `filter[keyword]` trên `books` trả đúng,
  /// tôn trọng phân trang. Xem `docs/api.md` mục 1b.
  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final data = await get('books', {
      'limit': _pageSize,
      'page': page,
      'filter[keyword]': q,
      'filter[state]': 'published',
    });
    return _map.stories(data);
  }

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async {
    final now = DateTime.now();
    // Ranking metruyencv theo tháng; map các loại về type hợp lệ.
    final rankType = switch (type) {
      LeaderboardType.overall || LeaderboardType.week => 'view',
      LeaderboardType.vote => 'vote',
      LeaderboardType.comment => 'comment',
    };
    final data = await get('books/ranking', {
      'gender': 1,
      'type': rankType,
      'month': now.month,
      'year': now.year,
      'limit': _pageSize,
      'page': page,
    });
    // Mỗi phần tử bọc truyện trong khoá `book`.
    return _map.stories(Json.objects(data).map((e) => e['book']).toList());
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final data = await get('books/$id', _kIncludeRelations);
    return _map.story(data as JsonMap);
  }

  /// Hai dải ở trang chi tiết. Tham số là `filter[author]` / `filter[creator]`
  /// — **không** phải `author.id` như `filter[genres.id]` (đối chiếu
  /// `getBooksV3ByAuthor` / `getBooksV3ByCreator` trong app gốc 1.4.4).
  @override
  Future<List<Story>> fetchStoriesByAuthor(String authorId, {int page = 1}) =>
      _relatedStories('author', authorId, page);

  @override
  Future<List<Story>> fetchStoriesByUploader(
    String uploaderId, {
    int page = 1,
  }) => _relatedStories('creator', uploaderId, page);

  Future<List<Story>> _relatedStories(String field, String id, int page) async {
    if (id.isEmpty) return const [];
    final data = await get('books', {
      'limit': _pageSize,
      'page': page,
      'filter[$field]': id,
      'filter[state]': 'published',
      ..._kIncludeRelations,
    });
    return _map.stories(data);
  }

  /// Thể loại lấy động từ `books/options` — danh sách hardcode trước đây sai id
  /// (gửi `3` tưởng "Ngôn Tình", server hiểu là "Huyền Huyễn") nên lọc ra toàn
  /// truyện lệch thể loại. Xem `docs/api.md` mục 1d.1.
  @override
  Future<List<Category>> fetchCategories() async {
    final data = await get('books/options', const {});
    return _map.genresFromOptions(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final data = await get('chapters', {
      'filter[book_id]': bookId,
      'limit': _pageSize,
      'page': page,
    });
    return _map.chapters(data);
  }

  /// Nguồn không có select-list; điều hướng dựa vào `next`/`previous` trong
  /// nội dung chương -> trả rỗng để trình đọc tự fallback.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    // KHÔNG gửi `hash`: chế độ hash trả về nội dung bị xáo trộn thứ tự đoạn.
    final data = await get('chapters/$id', const {});
    return _map.chapterContent(data as JsonMap, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc

  @override
  Future<void> login(String email, String password) async {
    final data = await post('auth/login', {
      'email': email,
      'password': password,
      'device_name': 'MeTruyenChu-Flutter',
    });
    final token = (data as Map<String, dynamic>)['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException('Đăng nhập thất bại.');
    }
    authToken = token;
    refreshToken = '';
  }

  @override
  Future<void> register(String email, String password) async {
    throw const ApiException(
      'Novel Fever chưa hỗ trợ đăng ký trong app — hãy đăng nhập.',
    );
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
    final data = await get('account', const {}, auth: true);
    final map = data is Map && data['user'] is Map ? data['user'] : data;
    return _map.user(map as JsonMap);
  }

  /// `chapterIndex` không dùng — server tự suy số chương từ `chapter_id`.
  @override
  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) async {
    if (!isAuthenticated) return;
    try {
      await post('readings', {'chapter_id': chapterId}, auth: true);
    } catch (_) {
      // Không chặn việc đọc — lỗi đã được log ở lớp HTTP.
    }
  }

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    if (!isAuthenticated) {
      throw const ApiException('Bạn cần đăng nhập.', statusCode: 401);
    }
    // Máy chủ tách danh sách theo giới -> quét cả hai rồi gộp.
    final merged = <Reading>[];
    final seen = <String>{};
    for (final gender in [1, 2]) {
      // KHÔNG nuốt lỗi: trang lỗi mà trả rỗng thì vòng đồng bộ tưởng hết danh
      // sách rồi dừng — tủ 788 bộ từng chỉ về được ~20 bộ vì vậy.
      final data = await _readingsPage(gender, page);
      for (final r in _map.readings(data)) {
        if (r.bookId.isNotEmpty && seen.add(r.bookId)) merged.add(r);
      }
    }
    merged.sort(
      (a, b) => (b.updatedAt ?? DateTime(1970)).compareTo(
        a.updatedAt ?? DateTime(1970),
      ),
    );
    return merged;
  }

  /// Một trang `readings` của một giới, thử lại **một lần** khi lỗi mạng/máy
  /// chủ chập chờn. 401 thì không thử lại — token chết, thử nữa cũng vậy.
  Future<dynamic> _readingsPage(int gender, int page) async {
    final query = {
      'filter[gender]': gender,
      'limit': 15,
      'page': page,
      'user_id': userId,
    };
    try {
      return await get('readings', query, auth: true);
    } on ApiException catch (e) {
      if (e.statusCode == 401) rethrow;
      await Future<void>.delayed(const Duration(seconds: 1));
      return get('readings', query, auth: true);
    }
  }

  @override
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (!isAuthenticated) return null;
    for (final gender in [1, 2]) {
      try {
        final data = await get('readings', {
          'filter[gender]': gender,
          'limit': 15,
          'page': 1,
          'user_id': userId,
        }, auth: true);
        for (final r in _map.readings(data)) {
          if (r.bookId == bookId) return r;
        }
      } catch (_) {
        // Bỏ qua.
      }
    }
    return null;
  }

  @override
  void dispose() => httpClient.close();
}
