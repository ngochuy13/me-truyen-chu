import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'chapter_crypto.dart';
import 'firebase_auth_rest.dart';

/// Lỗi có thông điệp thân thiện để hiển thị cho người dùng.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Trạng thái hoàn thành. Gửi qua `status` (backend hỗ trợ lọc server-side).
enum StatusFilter {
  all('Tất cả', null),
  updating('Đang ra', 'UPDATING'),
  completed('Hoàn thành', 'COMPLETED');

  const StatusFilter(this.label, this.value);
  final String label;
  final String? value;
}

/// Tiêu chí bảng xếp hạng (`/book/leaderboard/{type}`). Backend chủ yếu chỉ
/// phân biệt "tuần" với phần còn lại, nên ta lộ 2 chế độ chính.
enum LeaderboardType {
  overall('Toàn thời gian', 'view'),
  week('Trong tuần', 'week'),
  vote('Đề cử', 'vote'),
  comment('Bình luận', 'comment');

  const LeaderboardType(this.label, this.value);
  final String label;
  final String value;
}

/// Bộ lọc cho màn hình Home. Backend mới chỉ lọc được `status` + `categories`.
class StoryFilter {
  final StatusFilter status;
  final Category category;

  const StoryFilter({
    this.status = StatusFilter.all,
    this.category = kAllCategories,
  });

  StoryFilter copyWith({StatusFilter? status, Category? category}) {
    return StoryFilter(
      status: status ?? this.status,
      category: category ?? this.category,
    );
  }
}

/// Client gọi backend `metruyenchu.co`. Đóng gói envelope `{statusCode, data,
/// meta}`, phân trang và xử lý lỗi.
class MeTruyenApi {
  MeTruyenApi({http.Client? client, FirebaseAuthRest? firebaseAuth})
      : _client = client ?? http.Client(),
        _fb = firebaseAuth ?? FirebaseAuthRest();

  final http.Client _client;
  final FirebaseAuthRest _fb;

  static const int _pageSize = 20;

  /// Phiên đăng nhập hiện tại. `authToken` là Firebase idToken (Bearer). App
  /// backend không cấp token riêng — dùng luôn idToken; hết hạn thì làm mới
  /// bằng [refreshToken].
  String? authToken;
  String? refreshToken;
  String? userId;

  /// Được gọi mỗi khi idToken được làm mới -> lớp gọi lưu lại phiên mới.
  void Function(String idToken, String refreshToken, String userId)?
      onSessionRefreshed;

  bool get isAuthenticated => authToken != null && userId != null;

  Map<String, String> _headers({bool auth = false, bool json = false}) {
    return {
      'accept': 'application/json',
      if (json) 'content-type': 'application/json',
      if (auth && authToken != null) 'authorization': 'Bearer $authToken',
    };
  }

  void _log(String method, Uri uri, {int? status, Object? error}) {
    if (!kDebugMode) return;
    final result = error != null ? 'ERR $error' : 'HTTP $status';
    developer.log('$method $uri  ->  $result', name: 'MeTruyenApi');
  }

  /// Bóc `data` khỏi envelope; ném [ApiException] khi lỗi. [path] KHÔNG có `/`
  /// đầu (nối vào `apiBaseUrl`).
  Future<dynamic> _get(
    String path,
    Map<String, dynamic> query, {
    bool auth = false,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/$path').replace(
      queryParameters: query.isEmpty
          ? null
          : query.map((k, v) => MapEntry(k, v.toString())),
    );
    return _unwrap(await _send('GET', uri, auth: auth));
  }

  Future<dynamic> _post(String path, Map<String, dynamic> payload,
      {bool auth = false}) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/$path');
    return _unwrap(await _send('POST', uri, auth: auth, body: payload));
  }

  /// Gửi request; nếu idToken hết hạn (401) thì làm mới rồi thử lại một lần.
  Future<http.Response> _send(String method, Uri uri,
      {bool auth = false, Map<String, dynamic>? body, bool retried = false}) async {
    late final http.Response res;
    try {
      final headers = _headers(auth: auth, json: body != null);
      res = await (method == 'GET'
              ? _client.get(uri, headers: headers)
              : _client.post(uri, headers: headers, body: json.encode(body)))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      _log(method, uri, error: e);
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }
    _log(method, uri, status: res.statusCode);
    if (auth && res.statusCode == 401 && !retried && await _tryRefresh()) {
      return _send(method, uri, auth: auth, body: body, retried: true);
    }
    return res;
  }

  /// Làm mới idToken bằng refreshToken. Trả về `true` nếu thành công.
  Future<bool> _tryRefresh() async {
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

  /// Giải mã envelope chung. Luôn decode UTF-8 để không vỡ tiếng Việt.
  dynamic _unwrap(http.Response res) {
    dynamic body;
    try {
      body = json.decode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }

    if (res.statusCode == 401) {
      throw const ApiException('Phiên đăng nhập hết hạn. Đăng nhập lại.',
          statusCode: 401);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final message = body is Map ? body['message']?.toString() : null;
      throw ApiException(message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
          statusCode: res.statusCode);
    }
    return body is Map ? body['data'] : body;
  }

  // ---------------------------------------------------------------- Truyện

  /// Danh sách truyện (browse). Chỉ `status` + `categories` lọc server-side.
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final query = <String, dynamic>{'limit': _pageSize, 'page': page};
    if (filter.status.value != null) query['status'] = filter.status.value;
    if (filter.category.id.isNotEmpty) query['categories'] = filter.category.id;
    final data = await _get('book', query);
    return _mapList(data, Story.fromJson);
  }

  /// Tìm truyện theo tên. Từ khoá nằm trong đường dẫn: `/book/search/{keyword}`.
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final data = await _get(
      'book/search/${Uri.encodeComponent(q)}',
      {'limit': _pageSize, 'page': page},
    );
    return _mapList(data, Story.fromJson);
  }

  /// Bảng xếp hạng (`/book/leaderboard/{type}`) — trả thẳng danh sách truyện.
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async {
    final data = await _get(
      'book/leaderboard/${type.value}',
      {'limit': _pageSize, 'page': page},
    );
    return _mapList(data, Story.fromJson);
  }

  /// Chi tiết một truyện.
  Future<Story> fetchStoryDetail(String id) async {
    final data = await _get('book/id/$id', const {});
    return Story.fromJson(data as Map<String, dynamic>);
  }

  /// Danh sách thể loại (cho bộ lọc Home).
  Future<List<Category>> fetchCategories() async {
    final data = await _get('category', const {});
    return _mapList(data, Category.fromJson);
  }

  // --------------------------------------------------------------- Chương

  /// Danh sách chương của truyện, có phân trang.
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final data = await _get('chapter', {
      'bookId': bookId,
      'limit': _pageSize,
      'page': page,
    });
    return _mapList(data, Chapter.fromJson);
  }

  /// Toàn bộ chương (rút gọn) để điều hướng trước/sau trong trình đọc.
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final data = await _get('chapter/select-list', {'bookId': bookId});
    final items = _mapList(data, ChapterNavItem.fromJson)
        .where((e) => e.id.isNotEmpty)
        .toList();
    items.sort((a, b) => a.number.compareTo(b.number));
    return items;
  }

  /// Lấy và giải mã nội dung một chương (`/v2/chapters/{id}`).
  Future<ChapterContent> fetchChapterContent(String id) async {
    final data = await _get('v2/chapters/$id', const {}, auth: true);
    final map = data as Map<String, dynamic>;
    final raw = map['content']?.toString() ?? '';
    final locked = map['isLock'] == true ||
        (map['isUserUnlocked'] == false && ((map['price'] as num?) ?? 0) > 0);

    var paragraphs = const <String>[];
    if (raw.isNotEmpty) {
      try {
        paragraphs = ChapterCrypto.decryptParagraphs(raw);
      } catch (_) {
        throw const ApiException('Không giải mã được nội dung chương.');
      }
    }

    return ChapterContent(
      id: map['_id']?.toString() ?? id,
      bookId: map['bookId']?.toString() ?? '',
      name: (map['name']?.toString() ?? '').trim(),
      index: (map['number'] as num?)?.toInt() ?? 0,
      paragraphs: paragraphs,
      isLocked: locked,
    );
  }

  // ------------------------------------------------------- Tài khoản / đọc
  //
  // Xác thực: đăng nhập/đăng ký qua Firebase (Identity Toolkit REST) -> idToken;
  // dùng idToken làm `Authorization: Bearer` cho mọi request. `/auth/verify`
  // đồng bộ hồ sơ người dùng ở backend. idToken hết hạn được làm mới tự động
  // (xem [_tryRefresh]).

  /// Đăng nhập bằng email + mật khẩu (Firebase) rồi đồng bộ với backend.
  Future<void> login(String email, String password) async {
    _applySession(await _fb.signIn(email, password));
    await _verify();
  }

  /// Đăng ký tài khoản mới (Firebase) rồi đồng bộ với backend.
  Future<void> register(String email, String password) async {
    _applySession(await _fb.signUp(email, password));
    await _verify();
  }

  /// Khôi phục phiên đã lưu (gọi lúc khởi động).
  void restoreSession({
    required String idToken,
    required String refreshToken,
    required String userId,
  }) {
    authToken = idToken;
    this.refreshToken = refreshToken;
    this.userId = userId;
  }

  void _applySession(FirebaseSession s) {
    authToken = s.idToken;
    refreshToken = s.refreshToken;
    userId = s.localId;
  }

  /// Đồng bộ hồ sơ với backend (tạo user nếu chưa có). Bắt buộc sau đăng nhập.
  Future<void> _verify() async {
    await _post('auth/verify', const {}, auth: true);
  }

  /// Thông tin tài khoản của phiên hiện tại (cần [authToken]).
  Future<AppUser> fetchAccount() async {
    final data = await _get('user/me', const {}, auth: true);
    final map = data is Map && data['user'] is Map ? data['user'] : data;
    return AppUser.fromJson(map as Map<String, dynamic>);
  }

  /// Ghi nhận đã đọc một chương. Chạy ngầm, bỏ qua lỗi. Backend yêu cầu cả
  /// `bookId` lẫn `chapterId`.
  Future<void> trackReading(String bookId, String chapterId) async {
    if (!isAuthenticated) return;
    try {
      await _post('reading-state',
          {'bookId': bookId, 'chapterId': chapterId}, auth: true);
    } catch (_) {
      // Không chặn việc đọc nếu ghi nhận thất bại.
    }
  }

  /// Danh sách truyện đang đọc (`/v2/users/me/reading-history`, cần đăng nhập).
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    if (!isAuthenticated) {
      throw const ApiException('Bạn cần đăng nhập.', statusCode: 401);
    }
    final data = await _get(
      'v2/users/me/reading-history',
      {'limit': 15, 'page': page},
      auth: true,
    );
    final list = _mapList(data, Reading.fromJson)
        .where((r) => r.bookId.isNotEmpty)
        .toList();
    list.sort((a, b) => (b.updatedAt ?? DateTime(1970))
        .compareTo(a.updatedAt ?? DateTime(1970)));
    return list;
  }

  /// Tiến độ đọc của một truyện (`/reading-state/book/{bookId}`). Null nếu chưa
  /// đọc hoặc chưa đăng nhập.
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (!isAuthenticated) return null;
    try {
      final data = await _get('reading-state/book/$bookId', const {}, auth: true);
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return Reading.fromJson(data);
      }
    } catch (_) {
      // Bỏ qua, coi như chưa có tiến độ.
    }
    return null;
  }

  List<T> _mapList<T>(dynamic data, T Function(Map<String, dynamic>) fromJson) {
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(fromJson)
        .toList(growable: false);
  }

  void dispose() {
    _client.close();
    _fb.dispose();
  }
}
