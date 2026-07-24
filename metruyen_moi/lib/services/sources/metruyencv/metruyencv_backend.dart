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
import 'metruyencv_mapper.dart';

/// Laravel. Cùng backend với `backend.metruyencv.com` — đổi host thoải mái.
/// Xem `docs/api.md`.
const String _kBaseUrl = 'https://worker.metruyencv.com/api';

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
  String get baseUrl => _kBaseUrl;
  @override
  String get logName => 'MeTruyenCV';

  final SourceMapper _map = const MetruyenCvMapper();

  static const int _pageSize = 20;

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'application/json, text/plain, */*',
    'x-app': 'MeTruyenChu',
    'Referer': 'https://metruyencv.com/',
    if (json) 'content-type': 'application/json',
    if (auth && authToken != null) 'authorization': 'Bearer $authToken',
  };

  @override
  dynamic unwrap(http.Response res) {
    final body = decodeBody(res);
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
      'sort': '-new_chap_at',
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

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final data = await get('books/search', {
      'keyword': q,
      'limit': _pageSize,
      'page': page,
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
    final data = await get('books/$id', const {});
    return _map.story(data as JsonMap);
  }

  @override
  Future<List<Category>> fetchCategories() async => _kGenres;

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
      try {
        final data = await get('readings', {
          'filter[gender]': gender,
          'limit': 15,
          'page': page,
          'user_id': userId,
        }, auth: true);
        for (final r in _map.readings(data)) {
          if (r.bookId.isNotEmpty && seen.add(r.bookId)) merged.add(r);
        }
      } catch (_) {
        // Một giới lỗi không chặn giới còn lại.
      }
    }
    merged.sort(
      (a, b) => (b.updatedAt ?? DateTime(1970)).compareTo(
        a.updatedAt ?? DateTime(1970),
      ),
    );
    return merged;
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

/// Thể loại tĩnh (`filter[genres.id]`) — nguồn không có endpoint liệt kê ổn định.
const List<Category> _kGenres = [
  Category(id: '1', name: 'Tiên Hiệp', slug: ''),
  Category(id: '2', name: 'Kiếm Hiệp', slug: ''),
  Category(id: '3', name: 'Ngôn Tình', slug: ''),
  Category(id: '4', name: 'Đam Mỹ', slug: ''),
  Category(id: '5', name: 'Quan Trường', slug: ''),
  Category(id: '6', name: 'Võ Hiệp', slug: ''),
  Category(id: '7', name: 'Tiểu Thuyết', slug: ''),
  Category(id: '8', name: 'Đô Thị', slug: ''),
  Category(id: '9', name: 'Khoa Huyễn', slug: ''),
  Category(id: '10', name: 'Huyền Huyễn', slug: ''),
  Category(id: '11', name: 'Dị Giới', slug: ''),
  Category(id: '12', name: 'Dị Năng', slug: ''),
  Category(id: '13', name: 'Quân Sự', slug: ''),
  Category(id: '14', name: 'Lịch Sử', slug: ''),
  Category(id: '15', name: 'Xuyên Không', slug: ''),
  Category(id: '16', name: 'Trọng Sinh', slug: ''),
  Category(id: '17', name: 'Trinh Thám', slug: ''),
  Category(id: '18', name: 'Thám Hiểm', slug: ''),
  Category(id: '19', name: 'Linh Dị', slug: ''),
  Category(id: '20', name: 'Light Novel', slug: ''),
];
