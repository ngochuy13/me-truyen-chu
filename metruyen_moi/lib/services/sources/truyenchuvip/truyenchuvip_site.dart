import '../../api_types.dart';

/// Cấu hình nguồn **Truyện Chữ Vip** (`truyenchuvip.com`) — WordPress SSR tự
/// cào: truyện ở `/truyen/`-tự-do (slug gốc kể cả tiếng Trung), chương ở
/// `/{slug}-{n}/`, thể loại ở `/category/{slug}`.
class TruyenChuVipSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenChuVipSite({required this.baseUrl});

  /// Trang danh sách theo sort. Site chưa có sort riêng — đổ về trang chủ.
  String listPath({required SortOption sort}) => switch (sort) {
        SortOption.latest || SortOption.newest || SortOption.mostRead ||
        SortOption.weeklyRead || SortOption.topRated ||
        SortOption.mostCommented =>
          '',
      };

  /// Trang thể loại — id là slug. Phân trang `?page`.
  String genrePath(String categoryId) => 'category/$categoryId';

  /// Trang chi tiết truyện — id là slug gốc (có thể chứa %-encoded).
  String bookPath(String slug) => slug;

  /// Trang chương — id là `{slug}/{slug}-{n}`; URL thật chỉ có phân đoạn cuối
  /// (`/{slug}-{n}/`) nên lấy phần sau `/` cuối.
  String chapterPath(String id) => id.split('/').last;
}

/// `truyenchuvip.com`.
const TruyenChuVipSite kTruyenChuVipSite =
    TruyenChuVipSite(baseUrl: 'https://truyenchuvip.com');
