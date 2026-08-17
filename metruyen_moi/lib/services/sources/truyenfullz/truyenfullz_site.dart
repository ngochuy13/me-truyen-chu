/// Cấu hình & cách dựng URL của nguồn **TruyenFullz** (`truyenfullz.com`).
///
/// Site render HTML phía server (Laravel), id truyện là **slug** (vd
/// `10-nam-buoc-len-phuong-vi-free`), chương là `chuong-{n}` trên cùng slug.
///
/// Khả năng site:
/// - Danh sách: `/tat-ca` — site **không** hỗ trợ query sort/status qua URL
///   (kết quả cố định theo thứ tự mới cập nhật) → khai đúng 1 sort mặc định.
/// - Thể loại: `/the-loai/{slug}` — có phân trang `?page=N`.
/// - Tìm kiếm: `/tim-kiem?key_word={q}` — có phân trang.
/// - Nội dung chương: `/truyen/{slug}/chuong-{n}` — `<p>` giữa `<article>`.
class TruyenFullzSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenFullzSite({required this.baseUrl});

  /// Trang danh sách toàn bộ: `GET /tat-ca`.
  String get allPath => 'tat-ca';

  /// Trang tìm kiếm: `GET /tim-kiem?key_word=`.
  String get searchPath => 'tim-kiem';

  /// Trang thể loại (category id là slug): `GET /the-loai/{slug}`.
  String categoryPath(String slug) => 'the-loai/$slug';

  /// Trang chi tiết truyện — id là slug: `GET /truyen/{slug}`.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang đọc chương — `GET /truyen/{slug}/chuong-{n}`.
  String chapterPath(String slug, int n) => 'truyen/$slug/chuong-$n';

  /// Trang tác giả — `GET /tac-gia/{slug}`.
  String authorPath(String slug) => 'tac-gia/$slug';
}

/// `truyenfullz.com` — TruyenFullz.
const TruyenFullzSite kTruyenFullzSite = TruyenFullzSite(
  baseUrl: 'https://truyenfullz.com',
);
