/// Cấu hình & cách dựng URL của nguồn **truyenhub.net** — Laravel render
/// server thật, tự cào HTML. Khác mọi theme WP đã dựng nên có source riêng.
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Lướt truyện = `/danh-sach` (danh sách phân trang `?page={n}`), thẻ
///   `div.novel-list-card` (bìa `googleusercontent`/`static.truyenfull.live`,
///   tác giả, `N chương`, trạng thái, thể loại — trạng thái là badge **thứ 2**).
/// - Thể loại lọc qua `/{slug}` (e.g. `/huyen-huyen`), phân trang `?page={n}`.
///   Danh mục đầy đủ ở `/the-loai` (dropdown `a.dropdown-item`).
/// - Truyện: `/truyen/{slug}/`; chương: `/truyen/{slug}/chuong-{n}` (không
///   dấu `/` cuối).
/// - Danh sách chương **đầy đủ** nằm ngay trong trang chi tiết, thẻ `a` có
///   `data-title="... - chương N: tên"` (tên sạch hơn chữ bị cắt `...`).
/// - Nội dung chương `#chapter-content` bên trong `article.chapter-content`,
///   ngắt dòng bằng `<br>`; điều hướng trước/sau qua `aria-label` trên thẻ
///   `a.btn-chapter-nav`.
class TruyenHubSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenHubSite({required this.baseUrl});

  /// Trang lướt truyện — danh sách đồng nhất + phân trang.
  String listPath() => 'danh-sach';

  /// `?page={n}` cho một đường dẫn danh sách (trang 1 không dấu query).
  String pagePath(String base, int page) =>
      page <= 1 ? base : '$base?page=$page';

  /// Trang thể loại `/{slug}`, phân trang `?page={n}`.
  String categoryPath(String slug, int page) =>
      page <= 1 ? slug : '$slug?page=$page';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug/';

  /// Trang đọc chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `truyenhub.net` — website đọc truyện chữ.
const TruyenHubSite kTruyenHubSite = TruyenHubSite(
  baseUrl: 'https://truyenhub.net',
);
