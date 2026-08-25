import '../../api_types.dart';

/// Cấu hình nguồn **Truyện Mới** (`truyenmoi.app`) — site Laravel SSR tự cào
/// HTML: danh sách card `<article itemscope Book>`, chi tiết khối meta sau
/// `<h1>`, nội dung chương `<div id="chapter-content">` (prose inline).
class TruyenMoiSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenMoiSite({required this.baseUrl});

  /// Trang danh sách theo sort. Các sort đều đổ về trang chủ (đa khu vực:
  /// trending, mới cập nhật, đề cử...), vì site không có đường phân sort riêng.
  String listPath({required SortOption sort}) => '';

  /// Trang thể loại — id là slug, phân trang `?page`.
  String genrePath(String categoryId) => 'truyen/the-loai/$categoryId';

  /// Trang index thể loại (điều hướng).
  String genresPath() => 'truyen/the-loai';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `truyenmoi.app`.
const TruyenMoiSite kTruyenMoiSite = TruyenMoiSite(
  baseUrl: 'https://truyenmoi.app',
);
