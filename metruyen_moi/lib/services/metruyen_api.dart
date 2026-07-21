import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/app_user.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'chapter_crypto.dart';

/// Lỗi có thông điệp thân thiện để hiển thị cho người dùng.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Tiêu chí sắp xếp cho danh sách truyện.
enum SortOption {
  newest('Mới cập nhật', '-new_chap_at'),
  newlyPosted('Mới đăng', '-published_at'),
  mostViewed('Xem nhiều', '-view_count'),
  topRated('Đánh giá cao', '-review_score'),
  mostDiscussed('Bình luận', '-comment_count');

  const SortOption(this.label, this.value);
  final String label;
  final String value;
}

/// Trạng thái hoàn thành.
enum StatusFilter {
  all('Tất cả', null),
  ongoing('Đang ra', 1),
  completed('Hoàn thành', 2);

  const StatusFilter(this.label, this.value);
  final String label;
  final int? value;
}

/// Đối tượng truyện (nam/nữ). Gửi qua `filter[gender]` (KHÔNG phải `sex`).
enum SexFilter {
  all('Tất cả', null),
  male('Truyện nam', 1),
  female('Truyện nữ', 2);

  const SexFilter(this.label, this.value);
  final String label;
  final int? value;
}

/// Tiêu chí bảng xếp hạng (`/books/ranking`, tham số `type`).
enum RankingType {
  view('Xem nhiều', 'view'),
  vote('Đề cử', 'vote'),
  comment('Bình luận', 'comment'),
  gift('Quà tặng', 'gift');

  const RankingType(this.label, this.value);
  final String label;
  final String value;
}

/// Thể loại truyện. Lọc qua `filter[genres.id]`. Danh sách lấy từ
/// `worker.metruyencv.com/api/books/options` (nam + nữ).
class Genre {
  final int id;
  final String name;
  const Genre(this.id, this.name);

  @override
  bool operator ==(Object other) => other is Genre && other.id == id;
  @override
  int get hashCode => id;
}

/// Mục "tất cả" (không lọc thể loại).
const Genre kAllGenres = Genre(0, 'Thể loại');

/// Toàn bộ thể loại (12 truyện nam + 7 truyện nữ).
const List<Genre> kGenres = [
  kAllGenres,
  Genre(2, 'Tiên Hiệp'),
  Genre(3, 'Huyền Huyễn'),
  Genre(4, 'Khoa Huyễn'),
  Genre(5, 'Võng Du'),
  Genre(6, 'Đô Thị'),
  Genre(7, 'Đồng Nhân'),
  Genre(8, 'Dã Sử'),
  Genre(9, 'Cạnh Kỹ'),
  Genre(11, 'Huyền Nghi'),
  Genre(12, 'Kiếm Hiệp'),
  Genre(20, 'Kỳ Ảo'),
  Genre(22, 'Light Novel'),
  Genre(10, 'Hiện Đại Ngôn Tình'),
  Genre(13, 'Huyền Huyễn Ngôn Tình'),
  Genre(14, 'Tiên Hiệp Kỳ Duyên'),
  Genre(15, 'Cổ Đại Ngôn Tình'),
  Genre(16, 'Huyền Nghi Thần Quái'),
  Genre(17, 'Khoa Huyễn Không Gian'),
  Genre(18, 'Lãng Mạn Thanh Xuân'),
];

/// Lọc theo số chương tối thiểu (áp dụng phía client).
enum ChapterFilter {
  all('Số chương', 0),
  gt100('> 100', 100),
  gt300('> 300', 300),
  gt500('> 500', 500),
  gt1000('> 1000', 1000);

  const ChapterFilter(this.label, this.min);
  final String label;
  final int min;
}

/// Thuộc tính truyện (`filter[type]`). `picked` = biên tập chọn lọc — feed
/// "trang chủ" giống app gốc (loại bỏ truyện chưa được duyệt/điểm 0). Khi đặt
/// type, máy chủ yêu cầu `limit` là bội số của 5 (app dùng 20 -> hợp lệ).
enum TypeFilter {
  picked('Chọn lọc', 'picked'),
  quality('Chất lượng cao', 'quality'),
  free('Miễn phí', 'free'),
  vip('Thu phí', 'vip'),
  all('Tất cả', null);

  const TypeFilter(this.label, this.value);
  final String label;
  final String? value;
}

/// Bộ lọc gộp cho màn hình Home.
class StoryFilter {
  final SortOption sort;
  final StatusFilter status;
  final SexFilter sex;
  final ChapterFilter chapters;
  final Genre genre;
  final TypeFilter type;

  const StoryFilter({
    this.sort = SortOption.newest,
    this.status = StatusFilter.all,
    this.sex = SexFilter.all,
    this.chapters = ChapterFilter.all,
    this.genre = kAllGenres,
    this.type = TypeFilter.picked,
  });

  StoryFilter copyWith({
    SortOption? sort,
    StatusFilter? status,
    SexFilter? sex,
    ChapterFilter? chapters,
    Genre? genre,
    TypeFilter? type,
  }) {
    return StoryFilter(
      sort: sort ?? this.sort,
      status: status ?? this.status,
      sex: sex ?? this.sex,
      chapters: chapters ?? this.chapters,
      genre: genre ?? this.genre,
      type: type ?? this.type,
    );
  }
}

/// Client gọi API metruyencv. Đóng gói header, phân trang và xử lý lỗi.
class MeTruyenApi {
  MeTruyenApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const int _pageSize = 20;

  /// Phiên đăng nhập hiện tại (đặt sau khi [login] hoặc khôi phục token).
  String? authToken;
  int? userId;

  bool get isAuthenticated => authToken != null && userId != null;

  Map<String, String> _headers({bool auth = false, bool json = false}) {
    return {
      'accept': 'application/json, text/plain, */*',
      'x-app': 'MeTruyenChu',
      'Referer': 'https://metruyencv.com/',
      if (json) 'content-type': 'application/json',
      if (auth && authToken != null) 'authorization': 'Bearer $authToken',
    };
  }

  /// Log request ra console `flutter run` + DevTools (chỉ khi debug) để soi
  /// app đang "gọi đi đâu". Không chạy ở bản release.
  void _log(String method, Uri uri, {int? status, Object? error}) {
    if (!kDebugMode) return;
    final result = error != null ? 'ERR $error' : 'HTTP $status';
    developer.log('$method $uri  ->  $result', name: 'MeTruyenApi');
  }

  Future<dynamic> _get(
    String path,
    Map<String, dynamic> query, {
    bool auth = false,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/$path').replace(
      queryParameters:
          query.map((k, v) => MapEntry(k, v.toString())),
    );
    late final http.Response res;
    try {
      res = await _client
          .get(uri, headers: _headers(auth: auth))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      _log('GET', uri, error: e);
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }
    _log('GET', uri, status: res.statusCode);

    if (res.statusCode == 401) {
      throw const ApiException('Phiên đăng nhập hết hạn. Cập nhật token.',
          statusCode: 401);
    }

    dynamic body;
    try {
      body = json.decode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }

    if (res.statusCode != 200) {
      // Ưu tiên thông điệp lỗi từ máy chủ (vd 422 thiếu/sai tham số).
      final message = body is Map ? body['message']?.toString() : null;
      throw ApiException(message ?? 'Máy chủ trả về lỗi ${res.statusCode}.',
          statusCode: res.statusCode);
    }

    return body is Map ? body['data'] : body;
  }

  Future<dynamic> _post(String path, Map<String, dynamic> payload,
      {bool auth = false}) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/$path');
    late final http.Response res;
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

    final body = json.decode(utf8.decode(res.bodyBytes));
    if (res.statusCode == 200 || res.statusCode == 201) {
      return body is Map ? body['data'] : body;
    }
    // Ưu tiên thông điệp lỗi từ máy chủ (vd: sai mật khẩu).
    final message = body is Map ? body['message']?.toString() : null;
    throw ApiException(message ?? 'Lỗi ${res.statusCode}.',
        statusCode: res.statusCode);
  }

  /// Đăng nhập, trả về token. Không tự lưu — do lớp gọi quản lý.
  Future<String> login(String email, String password) async {
    final data = await _post('auth/login', {
      'email': email,
      'password': password,
      'device_name': 'MeTruyenChu-Flutter',
    });
    final token = (data as Map<String, dynamic>)['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException('Đăng nhập thất bại.');
    }
    return token;
  }

  /// Lấy thông tin tài khoản của phiên hiện tại (cần [authToken]).
  Future<AppUser> fetchAccount() async {
    final data = await _get('account', const {}, auth: true);
    final user = (data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
    return AppUser.fromJson(user);
  }

  /// Danh sách truyện theo bộ lọc, có phân trang.
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'limit': _pageSize,
      'page': page,
      'sort': filter.sort.value,
    };
    if (filter.status.value != null) {
      query['filter[status]'] = filter.status.value;
    }
    if (filter.sex.value != null) {
      // Tên param đúng là `gender` (không phải `sex`).
      query['filter[gender]'] = filter.sex.value;
    }
    if (filter.genre.id != 0) {
      query['filter[genres.id]'] = filter.genre.id;
    }
    if (filter.type.value != null) {
      query['filter[type]'] = filter.type.value;
    }
    final data = await _get('books', query);
    return _mapList(data, Story.fromJson);
  }

  /// Tìm truyện theo từ khoá. Dùng endpoint riêng `books/search` — `books`
  /// thường **bỏ qua** `keyword`. Trả rỗng nếu từ khoá trống.
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async {
    final q = keyword.trim();
    if (q.isEmpty) return const [];
    final data = await _get('books/search', {
      'keyword': q,
      'limit': _pageSize,
      'page': page,
    });
    return _mapList(data, Story.fromJson);
  }

  /// Bảng xếp hạng truyện theo tháng (`books/ranking`). Mỗi phần tử bọc truyện
  /// trong khoá `book` -> ta bóc ra. Máy chủ yêu cầu ĐỦ mọi tham số dưới đây.
  Future<List<Story>> fetchRanking({
    required int gender, // 1 = truyện nam, 2 = truyện nữ
    required RankingType type,
    required int month,
    required int year,
    int page = 1,
  }) async {
    final data = await _get('books/ranking', {
      'gender': gender,
      'type': type.value,
      'month': month,
      'year': year,
      'limit': _pageSize,
      'page': page,
    });
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map((e) => e['book'])
        .whereType<Map<String, dynamic>>()
        .map(Story.fromJson)
        .toList(growable: false);
  }

  /// Thông tin đầy đủ của một truyện (số chương, lượt xem, đánh giá...).
  Future<Story> fetchStoryDetail(int id) async {
    final data = await _get('books/$id', const {});
    return Story.fromJson(data as Map<String, dynamic>);
  }

  /// Danh sách chương của truyện, có phân trang.
  Future<List<Chapter>> fetchChapters(int bookId, {int page = 1}) async {
    final data = await _get('chapters', {
      'filter[book_id]': bookId,
      'limit': _pageSize,
      'page': page,
    });
    return _mapList(data, Chapter.fromJson);
  }

  /// Lấy và giải mã nội dung một chương.
  ///
  /// Ta tự sinh [hash] và gửi kèm; server trả nội dung mã hoá bằng chính
  /// hash đó, rồi giải mã cục bộ (xem [ChapterCrypto]).
  Future<ChapterContent> fetchChapterContent(int id, {int seed = 0}) async {
    final hash = ChapterCrypto.randomHash(seed == 0 ? id : seed);
    final data = await _get('chapters/$id', {'hash': hash}, auth: true);
    final map = data as Map<String, dynamic>;
    final raw = map['content']?.toString() ?? '';
    final locked = map['is_locked'] == true ||
        ((map['unlock_price'] as num?)?.toInt() ?? 0) > 0;

    var paragraphs = const <String>[];
    if (raw.isNotEmpty) {
      try {
        final text = ChapterCrypto.decrypt(raw, hash);
        paragraphs = text
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      } catch (_) {
        throw const ApiException('Không giải mã được nội dung chương.');
      }
    }

    return ChapterContent(
      id: (map['id'] as num?)?.toInt() ?? id,
      name: (map['name']?.toString() ?? '').trim(),
      index: (map['index'] as num?)?.toInt() ?? 0,
      paragraphs: paragraphs,
      isLocked: locked,
      nextId: _chapterId(map['next']),
      prevId: _chapterId(map['previous']),
    );
  }

  /// `next`/`previous` có thể là id (số) hoặc object `{id, index, ...}`.
  static int? _chapterId(dynamic v) {
    if (v is num) return v.toInt();
    if (v is Map && v['id'] is num) return (v['id'] as num).toInt();
    return null;
  }

  /// Ghi nhận đã đọc một chương -> cập nhật danh sách "Đang đọc" trên máy chủ.
  /// Chạy ngầm, bỏ qua lỗi; chỉ có tác dụng khi đã đăng nhập.
  Future<void> trackReading(int chapterId) async {
    if (!isAuthenticated) return;
    try {
      await _post('readings', {'chapter_id': chapterId}, auth: true);
    } catch (_) {
      // Không chặn việc đọc nếu ghi nhận thất bại.
    }
  }

  /// Danh sách truyện đang đọc của người dùng (cần đăng nhập).
  ///
  /// Máy chủ tách danh sách theo `gender` (1 = truyện nam, 2 = truyện nữ),
  /// nên ta lấy CẢ HAI rồi gộp lại để không bỏ sót truyện nào; sắp xếp theo
  /// lần đọc gần nhất.
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    if (userId == null) {
      throw const ApiException('Bạn cần đăng nhập.', statusCode: 401);
    }
    final merged = <Reading>[];
    final seen = <int>{};
    for (final gender in [1, 2]) {
      try {
        final data = await _get(
          'readings',
          {
            'filter[gender]': gender,
            'limit': 15,
            'page': page,
            'user_id': userId,
          },
          auth: true,
        );
        for (final r in _mapList(data, Reading.fromJson)) {
          if (seen.add(r.bookId)) merged.add(r);
        }
      } catch (_) {
        // Một giới lỗi không nên chặn giới còn lại.
      }
    }
    merged.sort((a, b) => (b.updatedAt ?? DateTime(1970))
        .compareTo(a.updatedAt ?? DateTime(1970)));
    return merged;
  }

  /// Tìm tiến độ đọc của một truyện trong danh sách "Đang đọc" (nếu có).
  /// Trả về null nếu chưa đọc hoặc chưa đăng nhập.
  Future<Reading?> fetchBookProgress(int bookId) async {
    if (userId == null) return null;
    for (final gender in [1, 2]) {
      try {
        final data = await _get(
          'readings',
          {'filter[gender]': gender, 'limit': 15, 'page': 1, 'user_id': userId},
          auth: true,
        );
        for (final r in _mapList(data, Reading.fromJson)) {
          if (r.bookId == bookId) return r;
        }
      } catch (_) {
        // Bỏ qua, coi như chưa có tiến độ.
      }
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

  void dispose() => _client.close();
}
