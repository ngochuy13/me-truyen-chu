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
import '../lono_crypto.dart';
import '../novel_backend.dart';

/// Backend `api.lonoapp.net` (Novel Fever / metruyencv — Laravel). Envelope
/// `{data, pagination, success, status, message}`, id là số, snake_case, chương
/// mã hoá kiểu hash (client tự sinh), đăng nhập Sanctum email/mật khẩu.
class LonoBackend extends NovelBackend {
  LonoBackend({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const int _pageSize = 20;

  @override
  bool get supportsRegister => false; // backend không cấp API đăng ký trong app

  @override
  bool get supportsGenderFilter => true;

  Map<String, String> _headers({bool auth = false, bool json = false}) {
    return {
      'accept': 'application/json, text/plain, */*',
      'x-app': 'MeTruyenChu',
      'Referer': 'https://metruyencv.com/',
      if (json) 'content-type': 'application/json',
      if (auth && authToken != null) 'authorization': 'Bearer $authToken',
    };
  }

  void _log(String method, Uri uri, {int? status, Object? error}) {
    if (!kDebugMode) return;
    final result = error != null ? 'ERR $error' : 'HTTP $status';
    developer.log('$method $uri  ->  $result', name: 'Lono');
  }

  Future<dynamic> _get(String path, Map<String, dynamic> query,
      {bool auth = false}) async {
    final uri = Uri.parse('${AppConfig.lonoBaseUrl}/$path').replace(
      queryParameters: query.isEmpty
          ? null
          : query.map((k, v) => MapEntry(k, v.toString())),
    );
    http.Response res;
    try {
      res = await _client
          .get(uri, headers: _headers(auth: auth))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      _log('GET', uri, error: e);
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }
    _log('GET', uri, status: res.statusCode);
    return _unwrap(res);
  }

  Future<dynamic> _post(String path, Map<String, dynamic> payload,
      {bool auth = false}) async {
    final uri = Uri.parse('${AppConfig.lonoBaseUrl}/$path');
    http.Response res;
    try {
      res = await _client
          .post(uri,
              headers: _headers(auth: auth, json: true),
              body: json.encode(payload))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      _log('POST', uri, error: e);
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }
    _log('POST', uri, status: res.statusCode);
    return _unwrap(res);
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
    final ok = res.statusCode >= 200 &&
        res.statusCode < 300 &&
        (body is! Map || body['success'] != false);
    if (!ok) {
      final message = body is Map ? body['message']?.toString() : null;
      throw ApiException(message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
          statusCode: res.statusCode);
    }
    return body is Map ? body['data'] : body;
  }

  // ---------------------------------------------------------------- Truyện

  @override
  Future<List<Story>> fetchStories(
      {required StoryFilter filter, int page = 1}) async {
    final query = <String, dynamic>{
      'limit': _pageSize,
      'page': page,
      'sort': '-new_chap_at',
    };
    final status = _statusValue(filter.status);
    if (status != null) query['filter[status]'] = status;
    if (filter.category.id.isNotEmpty) {
      query['filter[genres.id]'] = filter.category.id;
    }
    // Lọc giới (nam/nữ). Yêu cầu limit là bội số của 5 (đã dùng 20).
    if (filter.sex.value != null) query['filter[gender]'] = filter.sex.value;
    final data = await _get('books', query);
    return _mapList(data, Story.fromLono);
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
    final data = await _get(
        'books/search', {'keyword': q, 'limit': _pageSize, 'page': page});
    return _mapList(data, Story.fromLono);
  }

  @override
  Future<List<Story>> fetchRanking(
      {required LeaderboardType type, int page = 1}) async {
    final now = DateTime.now();
    // Ranking metruyencv theo tháng; map các loại về type hợp lệ.
    final rankType = switch (type) {
      LeaderboardType.overall || LeaderboardType.week => 'view',
      LeaderboardType.vote => 'vote',
      LeaderboardType.comment => 'comment',
    };
    final data = await _get('books/ranking', {
      'gender': 1,
      'type': rankType,
      'month': now.month,
      'year': now.year,
      'limit': _pageSize,
      'page': page,
    });
    if (data is! List) return const [];
    // Mỗi phần tử bọc truyện trong khoá `book`.
    return data
        .whereType<Map<String, dynamic>>()
        .map((e) => e['book'])
        .whereType<Map<String, dynamic>>()
        .map(Story.fromLono)
        .toList();
  }

  @override
  Future<Story> fetchStoryDetail(String id) async {
    final data = await _get('books/$id', const {});
    return Story.fromLono(data as Map<String, dynamic>);
  }

  @override
  Future<List<Category>> fetchCategories() async => kLonoGenres;

  // --------------------------------------------------------------- Chương

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    final data = await _get('chapters',
        {'filter[book_id]': bookId, 'limit': _pageSize, 'page': page});
    return _mapList(data, Chapter.fromLono);
  }

  /// lonoapp không có select-list; điều hướng dựa vào `next`/`previous` trong
  /// nội dung chương -> trả rỗng để trình đọc tự fallback.
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    // KHÔNG gửi `hash`: chế độ hash trả về nội dung bị xáo trộn thứ tự đoạn.
    final data = await _get('chapters/$id', const {});
    final map = data as Map<String, dynamic>;
    final raw = map['content']?.toString() ?? '';
    final name = (map['name']?.toString() ?? '').trim();
    final locked = map['is_locked'] == true ||
        ((map['unlock_price'] as num?)?.toInt() ?? 0) > 0;

    var paragraphs = const <String>[];
    if (raw.isNotEmpty) {
      paragraphs = LonoCrypto.decryptParagraphs(raw, title: name);
    }
    return ChapterContent(
      id: (map['id'] ?? id).toString(),
      bookId: (map['book_id'] ?? '').toString(),
      name: name,
      index: (map['index'] as num?)?.toInt() ?? 0,
      paragraphs: paragraphs,
      isLocked: locked,
      nextId: _chapterId(map['next']),
      prevId: _chapterId(map['previous']),
    );
  }

  /// `next`/`previous` có thể là số hoặc object `{id, ...}`.
  static String? _chapterId(dynamic v) {
    if (v is num) return v.toInt().toString();
    if (v is Map && v['id'] != null) return v['id'].toString();
    return null;
  }

  // ------------------------------------------------------- Tài khoản / đọc

  @override
  Future<void> login(String email, String password) async {
    final data = await _post('auth/login', {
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
        'Novel Fever chưa hỗ trợ đăng ký trong app — hãy đăng nhập.');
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
    final data = await _get('account', const {}, auth: true);
    final map = data is Map && data['user'] is Map ? data['user'] : data;
    return AppUser.fromLono(map as Map<String, dynamic>);
  }

  @override
  /// `chapterIndex` không dùng — server tự suy số chương từ `chapter_id`.
  @override
  Future<void> trackReading(
      String bookId, String chapterId, int chapterIndex) async {
    if (!isAuthenticated) return;
    try {
      await _post('readings', {'chapter_id': chapterId}, auth: true);
    } catch (e) {
      _log('POST', Uri.parse('readings'), error: e); // không chặn việc đọc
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
        final data = await _get('readings', {
          'filter[gender]': gender,
          'limit': 15,
          'page': page,
          'user_id': userId,
        }, auth: true);
        for (final r in _mapList(data, Reading.fromLono)) {
          if (r.bookId.isNotEmpty && seen.add(r.bookId)) merged.add(r);
        }
      } catch (_) {
        // Một giới lỗi không chặn giới còn lại.
      }
    }
    merged.sort((a, b) => (b.updatedAt ?? DateTime(1970))
        .compareTo(a.updatedAt ?? DateTime(1970)));
    return merged;
  }

  @override
  Future<Reading?> fetchBookProgress(String bookId) async {
    if (!isAuthenticated) return null;
    for (final gender in [1, 2]) {
      try {
        final data = await _get('readings', {
          'filter[gender]': gender,
          'limit': 15,
          'page': 1,
          'user_id': userId,
        }, auth: true);
        for (final r in _mapList(data, Reading.fromLono)) {
          if (r.bookId == bookId) return r;
        }
      } catch (_) {
        // Bỏ qua.
      }
    }
    return null;
  }

  List<T> _mapList<T>(dynamic data, T Function(Map<String, dynamic>) fromJson) {
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(fromJson).toList();
  }

  @override
  void dispose() => _client.close();
}
