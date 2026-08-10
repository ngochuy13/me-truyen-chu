/// Một bộ truyện, đã chuẩn hoá về dạng dùng chung cho mọi nguồn.
///
/// Model thuần dữ liệu — việc dịch JSON của từng nguồn nằm ở `SourceMapper`.
class Story {
  final String id;
  final String name;
  final String slug;
  final String synopsis;
  final String author;

  /// Id tác giả — chỉ để lấy dải "Cùng tác giả" ở trang chi tiết. Rỗng khi
  /// nguồn không trả (dữ liệu mức danh sách thường thiếu, phải tải chi tiết).
  final String authorId;

  /// Người đăng truyện lên nguồn (khác tác giả). `null` khi nguồn không có.
  final Uploader? uploader;
  final String statusName;
  final int latestIndex; // số chương mới nhất
  final DateTime? newChapAt; // ngày ra chương mới
  final DateTime? publishedAt; // ngày đăng truyện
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
    this.authorId = '',
    this.uploader,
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

  /// Truyện rỗng — dùng khi nguồn trả mục "đang đọc" thiếu thông tin truyện.
  static const Story unknown = Story(
    id: '',
    name: '',
    slug: '',
    synopsis: '',
    author: '',
    statusName: '',
    latestIndex: 0,
    poster: Poster(),
  );

  /// Ngày hiển thị trên thẻ. Mặc định ngày ra chương mới; khi "Mới đăng" ưu tiên
  /// ngày đăng (fallback về newChapAt).
  DateTime? tileDate({bool published = false}) =>
      published ? (publishedAt ?? newChapAt) : newChapAt;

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
    latestIndex: (m['latest'] as num?)?.toInt() ?? 0,
    chapterCount: (m['latest'] as num?)?.toInt() ?? 0,
    viewCount: (m['views'] as num?)?.toInt() ?? 0,
    reviewScore: (m['rate'] as num?)?.toDouble() ?? 0,
    poster: Poster(url: m['cover']?.toString()),
  );
}

/// Người đăng truyện lên nguồn (metruyencv gọi là `creator`) — dùng cho dải
/// "Cùng đăng bởi ..." ở trang chi tiết.
class Uploader {
  final String id;
  final String name;

  const Uploader({required this.id, required this.name});
}

/// Ảnh bìa. Các nguồn trả nhiều dạng khác nhau -> mapper quy về một url.
class Poster {
  final String? url;

  const Poster({this.url});

  /// Url cho danh sách (nhỏ) và cho trang chi tiết (lớn) — hiện chỉ có 1 cỡ.
  String? get list => url;
  String? get cover => url;
}
