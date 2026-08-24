/// Cấu hình & cách dựng URL của nguồn **doctruyenvn.com** — site tự dựng
/// (framework riêng, không phải Madara/TruyenFull/vdtnovel) nên là source riêng.
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Lướt truyện = trang chủ (băng `.list-group-item`), **không phân trang**.
/// - Thể loại lọc qua `/the-loai/{slug}/`, phân trang `?page={n}`.
/// - Tìm kiếm `/tim-truyen?q=` trả ít kết quả (chỉ UI lọc) -> tắt `search`.
/// - Truyện: `/{slug}/` — chứa cả thông tin đầy đủ và **cửa sổ chương** (20
///   chương) kèm phân trang `?page={n}`.
/// - Chương: `/{slug}/chuong-{n}/`; nội dung trong `#chapterContent` (thẻ `<p>`).
///   Switch chương qua `/next`/`/prev` (302 tới URL chương thật) — không dùng.
/// - Bìa truyện: `/storage/story/{id}/...` (URL đầy đủ).
class DocTruyenVnSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const DocTruyenVnSite({required this.baseUrl});

  /// Trang chủ cho lướt truyện (không phân trang).
  String listPath() => '';

  /// Trang thể loại `/the-loai/{slug}/` (phân trang `?page=`).
  String categoryPath(String slug, int page) => page <= 1
      ? 'the-loai/$slug/'
      : 'the-loai/$slug/?page=$page';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => '$slug/';

  /// Trang chương (trang 1) của truyện.
  String chapterListPath(String slug, int page) => page <= 1
      ? '$slug/'
      : '$slug/?page=$page';

  /// Trang đọc chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => '$id/';
}

/// `doctruyenvn.com` — website đọc truyện chữ online.
const DocTruyenVnSite kDocTruyenVnSite = DocTruyenVnSite(
  baseUrl: 'https://doctruyenvn.com',
);
