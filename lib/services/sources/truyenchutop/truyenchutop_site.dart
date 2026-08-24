/// Cấu hình & cách dựng URL của nguồn **truyenchu.top** — WordPress render
/// server thuần, theme `vdtnovel` (khác cả dòng madara lẫn truyenfull nên dựng
/// source riêng).
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Lướt truyện = các băng `.item` trên trang chủ (35 truyện), **không phân
///   trang** — `/page/2/` trả cùng trang; `/truyen-moi/`, `/truyen-hot/`,
///   `/truyen-hoan-thanh/` đều 404.
/// - Thể loại lọc qua `/category/{slug}/` (`h3.truyen-title`), phân trang WP
///   chuẩn `/category/{slug}/page/{n}/`.
/// - Tìm kiếm: `/?s=` chuyển hướng 302 tới `/search/{keyword}/`, phân trang
///   `/search/{keyword}/page/{n}/`.
/// - Truyện: `/{slug}/`; chương: `/{slug}/chuong-{n}/` (kèm dấu `/` cuối).
/// - Danh sách chương **phân trang AJAX**: trang chi tiết chỉ render 50 chương
///   đầu, phần còn lại lấy qua `POST /wp-admin/admin-ajax.php` với form
///   `action=tw_ajax&type=pagination&id={postId}&page={n}` trả JSON
///   `{"list_chap": "<html>", "pagination": "..."}`. `postId` nằm trong
///   `<input id="id_post" type="hidden" value="...">`.
/// - Nội dung chương `#chapter-c` ngắt dòng bằng `<br>`.
class TruyenChuTopSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  /// Host cuối `wp-admin/admin-ajax.php` — dựng trực tiếp (không qua [url]).
  final String ajaxUrl;

  const TruyenChuTopSite({required this.baseUrl, required this.ajaxUrl});

  /// Trang chủ cho lướt truyện (không phân trang).
  String listPath() => '';

  /// Trang thể loại `/category/{slug}/`.
  String categoryPath(String slug, int page) => page <= 1
      ? 'category/$slug/'
      : 'category/$slug/page/$page/';

  /// Trang tìm kiếm — `/?s=` 302 tới đây nên xài thẳng `/search/`.
  String searchPath(String keyword, int page) => page <= 1
      ? 'search/$keyword/'
      : 'search/$keyword/page/$page/';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => '$slug/';

  /// Trang đọc chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => '$id/';
}

/// `truyenchu.top` — website đọc truyện online.
const TruyenChuTopSite kTruyenChuTopSite = TruyenChuTopSite(
  baseUrl: 'https://truyenchu.top',
  ajaxUrl: 'https://truyenchu.top/wp-admin/admin-ajax.php',
);
