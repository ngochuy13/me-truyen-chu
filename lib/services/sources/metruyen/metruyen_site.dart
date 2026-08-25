import '../../api_types.dart';

/// Cấu hình nguồn **MeTruyen** (`metruyen.org`) — theme WordPress `init-manga`
/// (truyện NP, sáng tác + edit). Asset đồng gốc: `/wp-content/uploads/...`.
///
/// Điểm khác Madara ở chỗ mục lục chương **phân trang** theo `/page/{n}/`:
/// - Danh sách: `/truyen/` — card `uk-panel` (ảnh bìa `img.image-3-4`, tên
///   `h3 > a`, nút tới chương mới nhất `chuong-{n}/`).
/// - Chi tiết: `/truyen/{slug}/` — `h1`, meta `Tác giả:`, `Tình trạng:`,
///   tóm tắt trong tab `#tab-overview`, mục lục `.chapter-list` theo trang.
/// - Chương: `/truyen/{slug}/chuong-{n}/` — nội dung trong `#chapter-content`.
class MetruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const MetruyenSite({required this.baseUrl});

  /// Trang danh sách theo sort. Site không có sort riêng — đổ về `/truyen/`
  /// (liệt kê mọi truyện).
  String listPath({required SortOption sort}) => 'truyen';

  /// Trang thể loại — site chưa tách thể loại; đổ về danh sách.
  String genrePath(String categoryId) => 'truyen';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `metruyen.org`.
const MetruyenSite kMetruyenSite = MetruyenSite(
  baseUrl: 'https://metruyen.org',
);
