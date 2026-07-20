/// Một bộ truyện trả về từ metruyencv.
///
/// API trả về hai mức chi tiết: danh sách (`/books`) có ít trường hơn,
/// còn chi tiết (`/books/{id}`) bổ sung số chương, lượt xem, đánh giá...
/// Model này khoan dung với trường thiếu để dùng chung cho cả hai.
class Story {
  final int id;
  final String name;
  final String slug;
  final String synopsis;
  final String author;
  final String statusName;
  final int latestIndex;
  final DateTime? newChapAt; // thời điểm ra chương mới nhất
  final DateTime? publishedAt; // thời điểm đăng truyện (dùng cho sort "Mới đăng")
  final Poster poster;

  // Các trường thống kê (thường chỉ có ở API chi tiết).
  final int chapterCount;
  final int viewCount;
  final int wordCount;
  final int voteCount;
  final double reviewScore;
  final int bookmarkCount;
  final List<String> genres;

  const Story({
    required this.id,
    required this.name,
    required this.slug,
    required this.synopsis,
    required this.author,
    required this.statusName,
    required this.latestIndex,
    required this.poster,
    this.newChapAt,
    this.publishedAt,
    this.chapterCount = 0,
    this.viewCount = 0,
    this.wordCount = 0,
    this.voteCount = 0,
    this.reviewScore = 0,
    this.bookmarkCount = 0,
    this.genres = const [],
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      synopsis: json['synopsis']?.toString() ?? '',
      author: _parseAuthor(json),
      statusName: json['status_name']?.toString() ?? '',
      latestIndex: _asInt(json['latest_index']),
      newChapAt: DateTime.tryParse(json['new_chap_at']?.toString() ?? ''),
      publishedAt: DateTime.tryParse(json['published_at']?.toString() ?? ''),
      poster: Poster.fromJson(json['poster']),
      chapterCount: _asInt(json['chapter_count']),
      viewCount: _asInt(json['view_count']),
      wordCount: _asInt(json['word_count']),
      voteCount: _asInt(json['vote_count']),
      reviewScore: _asDouble(json['review_score']),
      bookmarkCount: _asInt(json['bookmark_count']),
      genres: _parseGenres(json['genres']),
    );
  }

  /// Ngày hiển thị trên thẻ. Mặc định là ngày ra chương mới nhất; khi đang sắp
  /// xếp "Mới đăng" thì ưu tiên ngày đăng (fallback về new_chap_at nếu thiếu).
  DateTime? tileDate({bool published = false}) =>
      published ? (publishedAt ?? newChapAt) : newChapAt;

  static String _parseAuthor(Map<String, dynamic> json) {
    final author = json['author'];
    if (author is List && author.isNotEmpty) {
      final name = author.first is Map ? author.first['name'] : author.first;
      if (name != null) return name.toString();
    } else if (author is Map && author['name'] != null) {
      return author['name'].toString();
    }
    return 'Đang cập nhật';
  }

  static List<String> _parseGenres(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => (e is Map ? e['name'] : e)?.toString() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static int _asInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static double _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }
}

/// Ảnh bìa nhiều kích cỡ.
class Poster {
  final String? thumb; // 150
  final String? medium; // 300
  final String? large; // 600

  const Poster({this.thumb, this.medium, this.large});

  factory Poster.fromJson(dynamic json) {
    if (json is Map) {
      return Poster(
        thumb: json['150']?.toString(),
        medium: json['300']?.toString(),
        large: json['600']?.toString(),
      );
    }
    return const Poster();
  }

  /// Url nhỏ cho danh sách.
  String? get list => thumb ?? medium ?? large;

  /// Url lớn cho trang chi tiết.
  String? get cover => large ?? medium ?? thumb;
}
