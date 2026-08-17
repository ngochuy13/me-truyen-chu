/// Cấu hình & cách dựng URL của nguồn **truyendocmoi.com** — site tự dựng
/// (WordPress + theme riêng `sottheme`) nên là source riêng.
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Lướt truyện = trang chủ (băng card lớn), **không phân trang**.
/// - Thể loại lọc qua `/the-loai/{slug}/`, phân trang WP `/the-loai/{slug}/page/{n}/`.
/// - Truyện: `/truyen/{slug}/` — chứa thông tin đầy đủ và **danh sách chương
///   đầy đủ** ngay trong trang chi tiết (không phân trang chương).
/// - Chương: `/truyen/{slug}/chuong-{n}/`; nội dung trong `#chapter-content`
///   (thẻ `<p>`), switch qua link chương thật (`/chuong-{n±1}/`).
/// - Bìa truyện: `/wp-content/uploads/...` (URL đầy đủ).
class TruyenDocMoiSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenDocMoiSite({required this.baseUrl});

  /// Trang chủ cho lướt truyện (không phân trang).
  String listPath() => '';

  /// Trang thể loại `/the-loai/{slug}/` (phân trang WP).
  String categoryPath(String slug, int page) => page <= 1
      ? 'the-loai/$slug/'
      : 'the-loai/$slug/page/$page/';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug/';

  /// Trang đọc chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id/';
}

/// `truyendocmoi.com` — website đọc truyện chữ online.
const TruyenDocMoiSite kTruyenDocMoiSite = TruyenDocMoiSite(
  baseUrl: 'https://truyendocmoi.com',
);
