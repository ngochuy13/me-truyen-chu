import 'package:http/http.dart' as http;

import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../api_types.dart';
import '../../firebase_auth_rest.dart';
import '../../json.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../../source/source_http.dart';
import '../../source/source_mapper.dart';
import 'metruyenchu_mapper.dart';

/// Node/MongoDB, response bọc `{statusCode, data, meta}`, khoá camelCase, id là
/// Mongo ObjectId ở `_id`. Xem `docs/api-metruyenchu-app.md`.
///
/// TODO(BE): chưa tìm được tên miền dự phòng nào **đã kiểm chứng là cùng CSDL**
/// nên nguồn này chỉ có một host — tên miền chết là mất nguồn cho tới khi phát
/// hành bản mới.
///
/// Ứng viên đã loại: `api.metruyenchu.vn` — NXDOMAIN, kiểm `2026-08-10` (kể cả
/// sống lại cũng không cắm thẳng được: nó dùng
/// `book/get-chapter-list-version-2/{slug}/13` trả base64, khác hẳn bộ endpoint
/// ở đây).
const String _kBaseUrl = 'https://api-app.metruyenchu.co/api';

/// Nguồn `api-app.metruyenchu.co`.
const NovelSource kMetruyenChuSource = NovelSource(
  id: 'metruyenchu',
  label: 'Mê Truyện Chữ',
  host: 'api-app.metruyenchu.co',
  description: 'Truyện tiếng Việt',
  capabilities: SourceCapabilities(
    // Chỉ có hai thứ tự, mỗi thứ tự là một endpoint riêng (xem [fetchStories]).
    sorts: [SortOption.latest, SortOption.newest],
  ),
  build: MetruyenChuBackend.new,
);

/// Client `api-app.metruyenchu.co` (Node/Mongo). Envelope `{statusCode, data,
/// meta}`, id là `_id`, chương mã hoá AES-256-CBC (dot-split), auth Firebase.
class MetruyenChuBackend extends NovelBackend with SourceHttp {
  MetruyenChuBackend({http.Client? client, FirebaseAuthRest? firebaseAuth})
    : httpClient = client ?? http.Client(),
      _fb = firebaseAuth ?? FirebaseAuthRest();

  @override
  final http.Client httpClient;
  @override
  List<String> get baseUrls => const [_kBaseUrl];
  @override
  String get logName => 'MeTruyenChu';

  final FirebaseAuthRest _fb;
  final SourceMapper _map = const MetruyenChuMapper();

  static const int _pageSize = 20;

  @override
  Map<String, String> headers({required bool auth, required bool json}) => {
    'accept': 'application/json',
    if (json) 'content-type': 'application/json',
    if (auth && authToken != null) 'authorization': 'Bearer $authToken',
  };

  /// idToken Firebase hết hạn -> làm mới bằng refreshToken rồi thử lại.
  @override
  Future<bool> refreshExpiredToken() async {
    final rt = refreshToken;
    if (rt == null || rt.isEmpty) return false;
    try {
      final s = await _fb.refresh(rt);
      if (s.idToken.isEmpty) return false;
      authToken = s.idToken;
      refreshToken = s.refreshToken;
      onSessionRefreshed?.call(s.idToken, s.refreshToken, userId ?? s.localId);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<dynamic> unwrap(http.Response res) async {
    final body = await decodeBody(res);
    if (res.statusCode == 401) {
      throw const ApiException(
        'Phiên đăng nhập hết hạn. Đăng nhập lại.',
        statusCode: 401,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final message = body is Map ? body['message']?.toString() : null;
      throw ApiException(
        message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
        statusCode: res.statusCode,
      );
    }
    return body is Map ? body['data'] : body;
  }

  // ---------------------------------------------------------------- Truyện

  /// Backend có hai endpoint danh sách, **không cái nào làm được cả hai việc**:
  ///
  /// | Endpoint | Thứ tự | Lọc `status`/`categories` |
  /// |----------|--------|---------------------------|
  /// | `book/latest` | `updatedAt` giảm dần (mới cập nhật) | ❌ bỏ qua sạch |
  /// | `book` | `createdAt` giảm dần (mới đăng) | ✅ |
  ///
  /// Nên endpoint chính là **cách sắp xếp người dùng chọn**: "Mới cập nhật" ->
  /// `book/latest` (khớp web `metruyenchu.co/danh-sach/truyen-moi`), "Truyện
  /// mới" -> `book`. Bật bộ lọc thì buộc phải quay về `book` dù đang chọn "Mới
  /// cập nhật" — hạn chế của API, mọi tham số `sort`/`order` đều bị làm ngơ.
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final status = _statusValue(filter.status);
    final category = filter.category.id;
    final filtered = status != null || category.isNotEmpty;
    final byUpdate = filter.sort == SortOption.latest && !filtered;
    final data = await get(byUpdate ? 'book/latest' : 'book', {
      'limit': _pageSize,
      'page': page,
      'status': ?status,
      if (category.isNotEmpty) 'categories': category,
    });
    return _map.stories(data);
  }

  String? _statusValue(StatusFilter s) => switch (s) {
    StatusFilter.all => null,
    StatusFilter.updating => 'UPDATING',
    StatusFilter.completed => 'COMPLETED',
  };

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final data = await get('book/search/${Uri.encodeComponent(q)}', {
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
    final data = await get('book/leaderboard/${type.value}', {
      'limit': _pageSize,
      'page': page,
    });
    return _map.stories(data);
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final data = await get('book/id/$id', const {});
    return _map.story(data as JsonMap);
  }

  /// Dải "Cùng tác giả". `author` nhận **ObjectId của tác giả** (`author._id`,
  /// nguồn dùng chung một id cho mọi truyện của một người) — `authorId`,
  /// `authorSlug`, `author=<slug>` đều bị server làm ngơ hoặc lỗi.
  ///
  /// Không có "Cùng đăng bởi": payload truyện của nguồn này không có người đăng
  /// (`user`/`uploader` luôn `null`), nên [fetchStoriesByUploader] giữ mặc định
  /// rỗng và dải đó tự ẩn.
  @override
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async {
    if (authorId.isEmpty) return const [];
    final data = await get('book', {
      'author': authorId,
      'limit': _pageSize,
      'page': page,
    });
    return _map.stories(data);
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final data = await get('category', const {});
    return _map.categories(data);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final data = await get('chapter', {
      'bookId': bookId,
      'limit': _pageSize,
      'page': page,
    });
    return _map.chapters(data);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final data = await get('chapter/select-list', {'bookId': bookId});
    final items = _map.chapterNavs(data).where((e) => e.id.isNotEmpty).toList();
    items.sort((a, b) => a.number.compareTo(b.number));
    return items;
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final data = await get('v2/chapters/$id', const {}, auth: true);
    // Giải mã trong isolate — nội dung AES nặng, tránh giật frame khi vào chương.
    return _map.chapterContentAsync(data as JsonMap, fallbackId: id);
  }

  // ------------------------------------------------------- Tài khoản / đọc

  @override
  Future<void> login(String email, String password) async {
    _applySession(await _fb.signIn(email, password));
    await _verify();
  }

  @override
  Future<void> register(String email, String password) async {
    _applySession(await _fb.signUp(email, password));
    await _verify();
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

  void _applySession(FirebaseSession s) {
    authToken = s.idToken;
    refreshToken = s.refreshToken;
    userId = s.localId;
  }

  Future<void> _verify() async {
    await post('auth/verify', const {}, auth: true);
  }

  @override
  Future<AppUser> fetchAccount() async {
    final data = await get('user/me', const {}, auth: true);
    final map = data is Map && data['user'] is Map ? data['user'] : data;
    return _map.user(map as JsonMap);
  }

  @override
  /// ⚠️ `currentChapter` là bắt buộc: server chỉ dồn chương vào `readChapters`
  /// khi body có nó, mà `/v2/users/me/reading-history` lại **lọc theo
  /// `readChapters` khác rỗng**. Gửi thiếu -> POST vẫn `200 success` nhưng
  /// "Đang đọc" mãi rỗng (đã kiểm chứng trên API thật).
  @override
  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) async {
    if (!isAuthenticated) return;
    try {
      await post('reading-state', {
        'bookId': bookId,
        'chapterId': chapterId,
        'currentChapter': chapterIndex,
      }, auth: true);
    } catch (_) {
      // Không chặn việc đọc — lỗi đã được log ở lớp HTTP.
    }
  }

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    if (!isAuthenticated) {
      throw const ApiException('Bạn cần đăng nhập.', statusCode: 401);
    }
    final data = await get('v2/users/me/reading-history', {
      'limit': 15,
      'page': page,
    }, auth: true);
    final list = _map.readings(data).where((r) => r.bookId.isNotEmpty).toList();
    list.sort(
      (a, b) => (b.updatedAt ?? DateTime(1970)).compareTo(
        a.updatedAt ?? DateTime(1970),
      ),
    );
    return list;
  }

  @override
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (!isAuthenticated) return null;
    try {
      final data = await get(
        'reading-state/book/$bookId',
        const {},
        auth: true,
      );
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return _map.reading(data);
      }
    } catch (_) {
      // Bỏ qua.
    }
    return null;
  }

  @override
  void dispose() {
    httpClient.close();
    _fb.dispose();
  }
}
