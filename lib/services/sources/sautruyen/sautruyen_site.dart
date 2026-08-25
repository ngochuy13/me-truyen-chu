import '../../api_types.dart';

/// Cấu hình nguồn **Sâu Truyện** (`sautruyen.com`) — site *Next.js SSR* tự cào:
/// danh sách là trang chủ / trang thể loại (card `<article>`),
/// chi tiết `/truyen/{slug}`, chương `/truyen/{slug}/chuong-{n}-{tieu-de}`
/// với nội dung inline trong `<div data-reading-content="true">`.
class SauTruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const SauTruyenSite({required this.baseUrl});

  /// Trang danh sách. Site SSR danh sách trên trang chủ và trang thể loại;
  /// sort chỉ tồn tại dưới dạng tham số render phía client nên mọi sort đổ về
  /// trang chủ (đa khu vực đề cử/cập nhật).
  String listPath({required SortOption sort}) => '';

  /// Trang thể loại — id là slug.
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id là `{slug}/chuong-{n}-{tieu-de}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `sautruyen.com`.
const SauTruyenSite kSauTruyenSite = SauTruyenSite(
  baseUrl: 'https://sautruyen.com',
);
