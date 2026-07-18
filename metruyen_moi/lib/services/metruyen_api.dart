import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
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
  newest('Mới nhất', '-new_chap_at'),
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

/// Đối tượng truyện (nam/nữ).
enum SexFilter {
  all('Tất cả', null),
  male('Truyện nam', 1),
  female('Truyện nữ', 2);

  const SexFilter(this.label, this.value);
  final String label;
  final int? value;
}

/// Bộ lọc gộp cho màn hình Home.
class StoryFilter {
  final SortOption sort;
  final StatusFilter status;
  final SexFilter sex;

  const StoryFilter({
    this.sort = SortOption.newest,
    this.status = StatusFilter.all,
    this.sex = SexFilter.all,
  });

  StoryFilter copyWith({
    SortOption? sort,
    StatusFilter? status,
    SexFilter? sex,
  }) {
    return StoryFilter(
      sort: sort ?? this.sort,
      status: status ?? this.status,
      sex: sex ?? this.sex,
    );
  }
}

/// Client gọi API metruyencv. Đóng gói header, phân trang và xử lý lỗi.
class MeTruyenApi {
  MeTruyenApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const int _pageSize = 20;

  Map<String, String> _headers({bool auth = false}) {
    return {
      'accept': 'application/json, text/plain, */*',
      'x-app': 'MeTruyenChu',
      'Referer': 'https://metruyencv.com/',
      if (auth) 'authorization': 'Bearer ${AppConfig.readingToken}',
    };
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
    } catch (_) {
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }

    if (res.statusCode == 401) {
      throw const ApiException('Phiên đăng nhập hết hạn. Cập nhật token.',
          statusCode: 401);
    }
    if (res.statusCode != 200) {
      throw ApiException('Máy chủ trả về lỗi ${res.statusCode}.',
          statusCode: res.statusCode);
    }

    final body = json.decode(utf8.decode(res.bodyBytes));
    return body is Map ? body['data'] : body;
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
      query['filter[sex]'] = filter.sex.value;
    }
    final data = await _get('books', query);
    return _mapList(data, Story.fromJson);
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
    final data = await _get('chapters/$id', {'hash': hash});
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

  /// Danh sách truyện đang đọc của người dùng (cần token).
  Future<List<Reading>> fetchReadings({int page = 1}) async {
    final data = await _get(
      'readings',
      {
        'filter[gender]': 1,
        'limit': 15,
        'page': page,
        'user_id': AppConfig.userId,
      },
      auth: true,
    );
    return _mapList(data, Reading.fromJson);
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
