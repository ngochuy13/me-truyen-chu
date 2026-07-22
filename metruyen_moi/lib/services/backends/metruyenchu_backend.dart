import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import '../../config.dart';
import '../../models/app_user.dart';
import '../../models/category.dart';
import '../../models/chapter.dart';
import '../../models/chapter_content.dart';
import '../../models/reading.dart';
import '../../models/story.dart';
import '../api_types.dart';
import '../chapter_crypto.dart';
import '../firebase_auth_rest.dart';
import '../novel_backend.dart';

/// Backend `api-app.metruyenchu.co` (Node/Mongo). Envelope `{statusCode, data,
/// meta}`, id là `_id`, chương mã hoá AES-256-CBC (dot-split), auth Firebase.
class MetruyenchuBackend extends NovelBackend {
  MetruyenchuBackend({http.Client? client, FirebaseAuthRest? firebaseAuth})
      : _client = client ?? http.Client(),
        _fb = firebaseAuth ?? FirebaseAuthRest();

  final http.Client _client;
  final FirebaseAuthRest _fb;

  static const int _pageSize = 20;

  @override
  bool get supportsRegister => true;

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
    developer.log('$method $uri  ->  $result', name: 'Metruyenchu');
  }

  Future<dynamic> _get(String path, Map<String, dynamic> query,
      {bool auth = false}) async {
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

  /// Gửi request; idToken hết hạn (401) -> làm mới rồi thử lại một lần.
  Future<http.Response> _send(String method, Uri uri,
      {bool auth = false,
      Map<String, dynamic>? body,
      bool retried = false}) async {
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

  /// Backend có hai endpoint danh sách, **không cái nào làm được cả hai việc**:
  ///
  /// | Endpoint | Thứ tự | Lọc `status`/`categories` |
  /// |----------|--------|---------------------------|
  /// | `book/latest` | `updatedAt` giảm dần (mới cập nhật) | ❌ bỏ qua sạch |
  /// | `book` | `createdAt` giảm dần (mới đăng) | ✅ |
  ///
  /// Web `metruyenchu.co/danh-sach/truyen-moi` dùng `book/latest`, nên khi
  /// người dùng chưa bật bộ lọc nào ta cũng dùng nó để danh sách khớp web.
  /// Bật lọc thì buộc phải quay về `book` (đổi luôn thứ tự — hạn chế của API,
  /// mọi tham số `sort`/`order` đều bị server làm ngơ).
  @override
  Future<List<Story>> fetchStories(
      {required StoryFilter filter, int page = 1}) async {
    final status = _statusValue(filter.status);
    final category = filter.category.id;
    final filtered = status != null || category.isNotEmpty;
    final data = await _get(filtered ? 'book' : 'book/latest', {
      'limit': _pageSize,
      'page': page,
      'status': ?status,
      if (category.isNotEmpty) 'categories': category,
    });
    return _mapList(data, Story.fromJson);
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
    final data = await _get('book/search/${Uri.encodeComponent(q)}',
        {'limit': _pageSize, 'page': page});
    return _mapList(data, Story.fromJson);
  }

  @override
  Future<List<Story>> fetchRanking(
      {required LeaderboardType type, int page = 1}) async {
    final data = await _get('book/leaderboard/${type.value}',
        {'limit': _pageSize, 'page': page});
    return _mapList(data, Story.fromJson);
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final data = await _get('book/id/$id', const {});
    return Story.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final data = await _get('category', const {});
    return _mapList(data, Category.fromJson);
  }

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final data = await _get(
        'chapter', {'bookId': bookId, 'limit': _pageSize, 'page': page});
    return _mapList(data, Chapter.fromJson);
  }

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async {
    final data = await _get('chapter/select-list', {'bookId': bookId});
    final items = _mapList(data, ChapterNavItem.fromJson)
        .where((e) => e.id.isNotEmpty)
        .toList();
    items.sort((a, b) => a.number.compareTo(b.number));
    return items;
  }

  @override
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
    await _post('auth/verify', const {}, auth: true);
  }

  @override
  Future<AppUser> fetchAccount() async {
    final data = await _get('user/me', const {}, auth: true);
    final map = data is Map && data['user'] is Map ? data['user'] : data;
    return AppUser.fromJson(map as Map<String, dynamic>);
  }

  @override
  /// ⚠️ `currentChapter` là bắt buộc: server chỉ dồn chương vào `readChapters`
  /// khi body có nó, mà `/v2/users/me/reading-history` lại **lọc theo
  /// `readChapters` khác rỗng**. Gửi thiếu -> POST vẫn `200 success` nhưng
  /// "Đang đọc" mãi rỗng (đã kiểm chứng trên API thật).
  @override
  Future<void> trackReading(
      String bookId, String chapterId, int chapterIndex) async {
    if (!isAuthenticated) return;
    try {
      await _post(
          'reading-state',
          {
            'bookId': bookId,
            'chapterId': chapterId,
            'currentChapter': chapterIndex,
          },
          auth: true);
    } catch (e) {
      _log('POST', Uri.parse('reading-state'), error: e); // không chặn việc đọc
    }
  }

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    if (!isAuthenticated) {
      throw const ApiException('Bạn cần đăng nhập.', statusCode: 401);
    }
    final data = await _get('v2/users/me/reading-history',
        {'limit': 15, 'page': page},
        auth: true);
    final list = _mapList(data, Reading.fromJson)
        .where((r) => r.bookId.isNotEmpty)
        .toList();
    list.sort((a, b) => (b.updatedAt ?? DateTime(1970))
        .compareTo(a.updatedAt ?? DateTime(1970)));
    return list;
  }

  @override
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (!isAuthenticated) return null;
    try {
      final data =
          await _get('reading-state/book/$bookId', const {}, auth: true);
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return Reading.fromJson(data);
      }
    } catch (_) {
      // Bỏ qua.
    }
    return null;
  }

  List<T> _mapList<T>(dynamic data, T Function(Map<String, dynamic>) fromJson) {
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(fromJson).toList();
  }

  @override
  void dispose() {
    _client.close();
    _fb.dispose();
  }
}
