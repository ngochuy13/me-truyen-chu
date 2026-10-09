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

  /// Nguồn truyendocviet đánh dấu truyện VIP — hiện nhãn "VIP" trên thẻ và
  /// trang chi tiết. Mặc định `false` vì đa số nguồn không có khái niệm này.
  ///
  /// Chỉ hiện nhãn khi bản truyện thật sự đến từ nguồn VIP (xem [showVip]),
  /// không dựng cờ riêng cho từng nguồn ở UI.
  final bool isVip;

  /// Nguồn mà **bản truyện này** đến từ. Rỗng = bản của nguồn đang chọn (đường
  /// một-nguồn cũ: màn hình đã biết nguồn nên không cần ghi lại).
  ///
  /// Do lớp gom đa nguồn gắn vào sau khi backend trả về, không phải mapper —
  /// nhờ vậy 37 mapper không phải biết gì về chuyện gom nguồn.
  final String sourceId;

  /// Các bản **cùng một truyện** ở nguồn khác (site clone dùng chung kho).
  /// Mỗi phần tử đã gắn [sourceId] của nó và có [mirrors] rỗng — chỉ một tầng,
  /// không đệ quy. Rỗng với đường một-nguồn.
  final List<Story> mirrors;

  /// Số nguồn đang có truyện này (kể cả bản đại diện) — con số trên huy hiệu.
  int get sourceCount => mirrors.length + 1;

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
    this.isVip = false,
    this.sourceId = '',
    this.mirrors = const [],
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

  /// Vá những trường [other] có mà bản này thiếu.
  ///
  /// Trang chi tiết của vài nguồn **mỏng hơn** danh sách (vd `truyenfull.live`
  /// không ghi tổng số chương ở trang truyện) — tải chi tiết xong mà thay thẳng
  /// là số chương đang hiện tụt về 0. Chỉ vá chỗ trống, không đè dữ liệu mới.
  Story fillGapsFrom(Story other) => Story(
    id: id,
    name: name.isEmpty ? other.name : name,
    slug: slug.isEmpty ? other.slug : slug,
    synopsis: synopsis.isEmpty ? other.synopsis : synopsis,
    author: author,
    authorId: authorId.isEmpty ? other.authorId : authorId,
    uploader: uploader ?? other.uploader,
    statusName: statusName.isEmpty ? other.statusName : statusName,
    latestIndex: latestIndex == 0 ? other.latestIndex : latestIndex,
    poster: poster.url == null ? other.poster : poster,
    newChapAt: newChapAt ?? other.newChapAt,
    publishedAt: publishedAt ?? other.publishedAt,
    chapterCount: chapterCount == 0 ? other.chapterCount : chapterCount,
    viewCount: viewCount == 0 ? other.viewCount : viewCount,
    wordCount: wordCount == 0 ? other.wordCount : wordCount,
    voteCount: voteCount == 0 ? other.voteCount : voteCount,
    reviewScore: reviewScore == 0 ? other.reviewScore : reviewScore,
    bookmarkCount: bookmarkCount == 0 ? other.bookmarkCount : bookmarkCount,
    genres: genres.isEmpty ? other.genres : genres,
    // VIP quan trọng hơn "trống": một bên đánh dấu VIP thì giữ, đừng để bản
    // danh sách thiếu dữ liệu làm rơi nhãn khi gộp/chi tiết.
    isVip: isVip || other.isVip,
    // Nguồn gốc cũng chỉ **vá chỗ trống**, đúng như mọi trường khác.
    //
    // Dữ liệu chi tiết tải từ backend không mang nguồn gốc (mapper không biết
    // gì về chuyện gom nguồn), nên trang chi tiết gọi `full.fillGapsFrom(_story)`
    // là bản đầy đủ có `sourceId` rỗng: giữ nguyên vế trái thì trang vừa tải
    // xong là mất nguồn gốc lẫn danh sách nguồn trùng, dải chọn nguồn biến mất
    // ngay trước mắt người dùng.
    sourceId: sourceId.isEmpty ? other.sourceId : sourceId,
    mirrors: mirrors.isEmpty ? other.mirrors : mirrors,
  );

  /// Ngày hiển thị trên thẻ. Mặc định ngày ra chương mới; khi "Mới đăng" ưu tiên
  /// ngày đăng (fallback về newChapAt).
  DateTime? tileDate({bool published = false}) =>
      published ? (publishedAt ?? newChapAt) : newChapAt;

  /// Bản sao đã gắn nguồn gốc [sourceId] và danh sách [mirrors].
  ///
  /// Chỉ hai trường này đổi được — mọi trường khác là dữ liệu của backend, sửa
  /// ở tầng gom là đang bịa. Không dùng `copyWith` đủ 20 tham số vì không chỗ
  /// nào cần tới, mà cái gì sửa được thì sớm muộn cũng có người sửa.
  Story withOrigin(String sourceId, {List<Story> mirrors = const []}) => Story(
    id: id,
    name: name,
    slug: slug,
    synopsis: synopsis,
    author: author,
    authorId: authorId,
    uploader: uploader,
    statusName: statusName,
    latestIndex: latestIndex,
    poster: poster,
    newChapAt: newChapAt,
    publishedAt: publishedAt,
    chapterCount: chapterCount,
    viewCount: viewCount,
    wordCount: wordCount,
    voteCount: voteCount,
    reviewScore: reviewScore,
    bookmarkCount: bookmarkCount,
    genres: genres,
    isVip: isVip,
    sourceId: sourceId,
    mirrors: mirrors,
  );

  /// Có nên dán nhãn VIP không — chỉ nguồn truyendocviet đánh dấu loại này.
  bool get showVip => isVip && sourceId == 'truyendocviet';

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
