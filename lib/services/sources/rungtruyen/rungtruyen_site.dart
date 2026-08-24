import '../../api_types.dart';

/// Cấu hình nguồn **Rừng Truyện** (`rungtruyen.com`) — site WordPress (theme
/// Astra) SSR tự cào:
/// - Danh sách: `.category-item` trên trang chủ + `/category/{genre}/`.
/// - Truyện nằm dưới `/category/{genre}/{story}/` → id = `{genre}/{story}`.
/// - Chương ở `/chuong-{n}-{slug}/` (gốc site, không lồng theo category).
///
/// Lưu ý: site trả **http** (https bị lỗi TLS trên trang truyện/chương).
class RungTruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const RungTruyenSite({required this.baseUrl});

  /// Trang danh sách theo sort. Site chưa có sort riêng — đổ về trang chủ.
  String listPath({required SortOption sort}) => switch (sort) {
        SortOption.latest || SortOption.newest || SortOption.mostRead ||
        SortOption.weeklyRead || SortOption.topRated ||
        SortOption.mostCommented =>
          '',
      };

  /// Trang thể loại — id là slug genre (`/category/{genre}/`).
  String genrePath(String categoryId) => 'category/$categoryId';

  /// Trang chi tiết truyện — id là `{genre}/{story}`.
  String bookPath(String id) => 'category/$id';

  /// Trang chương — id là `{genre}/{story}/chuong-{n}-{slug}`; URL thật nằm ở
  /// gốc site (`/chuong-{n}-{slug}/`) nên lấy phần sau `/` cuối.
  String chapterPath(String id) => id.split('/').last;
}

/// `rungtruyen.com` — dùng **http** thay https (TLS lỗi trên trang con).
const RungTruyenSite kRungTruyenSite =
    RungTruyenSite(baseUrl: 'http://rungtruyen.com');
