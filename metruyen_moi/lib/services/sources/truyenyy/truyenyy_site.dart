/// Cấu hình & cách dựng URL của nguồn **truyenyy.mobi** — WordPress render
/// server thuần, cấu trúc ~ dòng truyenfull nhưng đổi cách đặt slug.
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Danh sách "mới cập nhật" = `/the-loai-khac/truyen-moi-cap-nhat/`, phân
///   trang `/page/{n}/`.
/// - Danh sách khác (`truyen-hot`, `truyen-khac`) cũng trong `/the-loai-khac/`.
/// - Thể loại lọc qua `/tag/{slug}/` (site gắn `itemprop="genre"` -> tag).
/// - Không có kiểu sắp xếp nào khác, không có bảng xếp hạng thật.
/// - Truyện: `/tieu-thuyet/{slug}/`; chương: `/{slug}/{chapterId}/` (id là số
///   nguyên của WP post, khác hẳn khuôn `chuong-{n}` của dòng truyenfull — lý do
///   không tái dùng engine truyenfull, phải dựng source riêng).
/// - Tìm kiếm WordPress chuẩn `/?s={keyword}`.
class TruyenYySite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenYySite({required this.baseUrl});

  /// Trang chính cho lướt truyện — chỉ có "mới cập nhật" là phân trang được
  /// (trang chủ là các băng `.item` rời rạc, đọc được nhưng ít).
  String listPath(int page) => page <= 1
      ? 'the-loai-khac/truyen-moi-cap-nhat/'
      : 'the-loai-khac/truyen-moi-cap-nhat/page/$page/';

  /// Trang thể loại `/tag/{slug}/` — phân trang WP chuẩn.
  String tagPath(String slug, int page) => page <= 1
      ? 'tag/$slug/'
      : 'tag/$slug/page/$page/';

  String authorPath(String slug, int page) => page <= 1
      ? 'tac-gia/$slug/'
      : 'tac-gia/$slug/page/$page/';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'tieu-thuyet/$slug/';

  /// Trang đọc chương — id là `{slug}/{chapterId}`.
  String chapterPath(String id) => '$id/';
}

/// `truyenyy.mobi` — website đọc truyện online.
///
/// **Chú ý (2026-08):** site hiện chỉ phục vụ HTTP — cert SSL của domain
/// `truyenyy.mobi` không khớp hostname (curl:60 no alternative certificate
/// subject name), nên truy cập qua `https://` thất bại. Dùng `http://` thay thế.
const TruyenYySite kTruyenYySite = TruyenYySite(
  baseUrl: 'http://truyenyy.mobi',
);
