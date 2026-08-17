import '../../api_types.dart';

/// Cấu hình đường dẫn của nguồn **ztruyen.vn** — WordPress theme `truyenbiz`.
/// id truyện là **slug** (vd `/yeu-em-nhieu-den-the/`), chương là
/// `/{slug}/{slug}-chuong-{n}-{tiêu đề}/` (lặp slug ở đầu path như idtruyen).
///
/// Danh sách là home `/?paged={n}` (32 truyện/trang), thể loại là term phẳng
/// `/{slug}/` (`/co-dai/`, `/dam-my/`…) với phân trang `/{slug}/page/{n}/`.
/// Tìm kiếm dùng `/?s={keyword}`. Danh sách chương đầy đủ KHÔNG
/// render HTML — phải POST `admin-ajax.php` với action `theme_get_chaps`
/// (nonce + `post_id` lấy từ trang chi tiết), mỗi lần 52 chương.
class ZtruyenSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const ZtruyenSite({required this.baseUrl});

  /// Trang danh sách theo kiểu sắp xếp — site chỉ có "mới cập nhật" thật sự,
  /// mọi sort khác đều quy về home `/?paged={n}`.
  String listPath(SortOption sort) => '';

  /// Trang thể loại — term phẳng `/{slug}/` (`/co-dai/`).
  String categoryPath(String slug) => slug;

  /// Trang chi tiết truyện — id là slug: `GET /{slug}/`.
  String bookPath(String slug) => slug;

  /// Trang đọc chương — id là `{slug}/{slug}-chuong-{n}-.../`.
  String chapterPath(String id) => id;

  /// Endpoint ajax lấy danh sách chương của theme `truyenbiz`.
  String chaptersAjaxPath() => 'wp-admin/admin-ajax.php';
}

/// `ztruyen.vn` — WordPress theme `truyenbiz.net`.
const ZtruyenSite kZtruyenSite = ZtruyenSite(baseUrl: 'https://ztruyen.vn');
