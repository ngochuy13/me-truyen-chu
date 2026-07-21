/// Một bộ truyện trả về từ backend `metruyenchu.co`.
///
/// API trả cùng một shape cho danh sách (`/book`) và chi tiết (`/book/id/{id}`);
/// chi tiết có thêm vài trường (vd `followers`). Model khoan dung với trường
/// thiếu để dùng chung. Id là Mongo ObjectId (chuỗi) ở khoá `_id`.
class Story {
  final String id;
  final String name;
  final String slug;
  final String synopsis;
  final String author;
  final String statusName;
  final int latestIndex; // số chương mới nhất (`lastChapter`)
  final DateTime? newChapAt; // ~ updatedAt
  final DateTime? publishedAt; // ~ createdAt
  final Poster poster;

  // Thống kê.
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
    final latest = _asInt(json['lastChapter']);
    return Story(
      id: json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slugId']?.toString() ?? '',
      synopsis: json['description']?.toString().trim().isNotEmpty == true
          ? json['description'].toString()
          : (json['shortDescription']?.toString() ?? ''),
      author: _parseAuthor(json['author']),
      statusName: _statusLabel(json['status']?.toString()),
      latestIndex: latest,
      newChapAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      publishedAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      poster: Poster.fromJson(json['cover']),
      chapterCount: latest, // backend không trả tổng riêng; latest ≈ tổng
      viewCount: _asInt(json['totalViews']),
      reviewScore: _rateAvg(json['rate']),
      bookmarkCount: _asInt(json['followers']),
      genres: _parseGenres(json['categories']),
    );
  }

  /// Map từ backend Laravel/metruyencv (lonoapp) — id là số, khoá snake_case.
  factory Story.fromLono(Map<String, dynamic> json) {
    return Story(
      id: (json['id'] ?? '').toString(),
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      synopsis: json['synopsis']?.toString() ?? '',
      author: _parseAuthor(json['author']),
      statusName: json['status_name']?.toString() ?? '',
      latestIndex: _asInt(json['latest_index']),
      newChapAt: DateTime.tryParse(json['new_chap_at']?.toString() ?? ''),
      publishedAt: DateTime.tryParse(json['published_at']?.toString() ?? ''),
      poster: Poster.fromLono(json['poster']),
      chapterCount: _asInt(json['chapter_count']),
      viewCount: _asInt(json['view_count']),
      wordCount: _asInt(json['word_count']),
      voteCount: _asInt(json['vote_count']),
      reviewScore: _asDouble(json['review_score']),
      bookmarkCount: _asInt(json['bookmark_count']),
      genres: _parseGenres(json['genres']),
    );
  }

  /// Ngày hiển thị trên thẻ. Mặc định ngày ra chương mới; khi "Mới đăng" ưu tiên
  /// ngày đăng (fallback về newChapAt).
  DateTime? tileDate({bool published = false}) =>
      published ? (publishedAt ?? newChapAt) : newChapAt;

  static String _parseAuthor(dynamic author) {
    if (author is Map && author['name'] != null) return author['name'].toString();
    if (author is List && author.isNotEmpty) {
      final first = author.first;
      final name = first is Map ? first['name'] : first;
      if (name != null) return name.toString();
    }
    if (author is String && author.isNotEmpty) return author;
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

  static double _rateAvg(dynamic rate) {
    if (rate is Map) return _asDouble(rate['avg']);
    return _asDouble(rate);
  }

  /// Chuẩn hoá trạng thái backend (`UPDATING`/`COMPLETED`) sang nhãn tiếng Việt.
  static String _statusLabel(String? status) {
    switch (status?.toUpperCase()) {
      case 'UPDATING':
        return 'Đang ra';
      case 'COMPLETED':
      case 'FULL':
        return 'Hoàn thành';
      case 'DROP':
      case 'PAUSED':
        return 'Tạm dừng';
      case null:
      case '':
        return '';
      default:
        return status![0].toUpperCase() + status.substring(1).toLowerCase();
    }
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

  // ----- Lưu gọn cho lịch sử đọc local (chỉ giữ trường cần render/mở lại) -----

  Map<String, dynamic> toStore() => {
        'id': id,
        'name': name,
        'slug': slug,
        'author': author,
        'status': statusName,
        'latest': latestIndex,
        'cover': poster.url,
        'views': viewCount,
        'rate': reviewScore,
      };

  factory Story.fromStore(Map<String, dynamic> m) => Story(
        id: m['id']?.toString() ?? '',
        name: m['name']?.toString() ?? '',
        slug: m['slug']?.toString() ?? '',
        synopsis: '',
        author: m['author']?.toString() ?? 'Đang cập nhật',
        statusName: m['status']?.toString() ?? '',
        latestIndex: _asInt(m['latest']),
        chapterCount: _asInt(m['latest']),
        viewCount: _asInt(m['views']),
        reviewScore: _asDouble(m['rate']),
        poster: Poster(url: m['cover']?.toString()),
      );
}

/// Ảnh bìa. Backend mới trả `cover: [{url, name}]` -> ta lấy url đầu tiên.
class Poster {
  final String? url;

  const Poster({this.url});

  factory Poster.fromJson(dynamic json) {
    if (json is List && json.isNotEmpty) {
      final first = json.first;
      final url = first is Map ? first['url']?.toString() : first?.toString();
      if (url != null && url.isNotEmpty) return Poster(url: url);
    } else if (json is Map && json['url'] != null) {
      return Poster(url: json['url'].toString());
    } else if (json is String && json.isNotEmpty) {
      return Poster(url: json);
    }
    return const Poster();
  }

  /// Poster lonoapp: object nhiều cỡ `{default, 600, 300, 150, ...}`.
  factory Poster.fromLono(dynamic json) {
    if (json is Map) {
      for (final k in ['600', '300', 'default', '150']) {
        final url = json[k]?.toString();
        if (url != null && url.startsWith('http')) return Poster(url: url);
      }
      final first = json.values.firstWhere(
          (v) => v.toString().startsWith('http'),
          orElse: () => null);
      if (first != null) return Poster(url: first.toString());
    } else if (json is String && json.startsWith('http')) {
      return Poster(url: json);
    }
    return const Poster();
  }

  /// Url cho danh sách (nhỏ) và cho trang chi tiết (lớn) — backend chỉ có 1 cỡ.
  String? get list => url;
  String? get cover => url;
}
