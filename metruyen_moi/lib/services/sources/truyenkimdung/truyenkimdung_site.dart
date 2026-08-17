import '../../api_types.dart';

/// Cấu hình nguồn **Truyện Kim Dung** (`truyenkimdung.net`) — thư viện truyện
/// võ hiệp Kim Dung SSR tự cào:
/// - Danh sách: ngay trang chủ — khối `a.story-card` (ảnh bìa `img`, tên `h2`,
///   pill trạng thái/Tân tu + số chương).
/// - Chi tiết: `/truyen/{slug}/` — `h1.story-title`, pill trạng thái, mô tả
///   `.story-description`, mục lục đầy đủ `.chapter-items` (mọi chương SSR).
/// - Chương: `/truyen/{slug}/hoi-{n}-{slug}/` — nội dung trong `.reader-content`.
///
/// Catalog nhỏ (tập trung truyện Kim Dung) nhưng đủ dùng, phân trang không cần.
class TruyenKimDungSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenKimDungSite({required this.baseUrl});

  /// Trang danh sách theo sort. Site không có sort riêng — đổ về trang chủ
  /// (liệt kê toàn bộ truyện).
  String listPath({required SortOption sort}) => switch (sort) {
        SortOption.latest || SortOption.newest || SortOption.mostRead ||
        SortOption.weeklyRead || SortOption.topRated ||
        SortOption.mostCommented =>
          '',
      };

  /// Trang thể loại — site chưa tách thể loại; đổ về trang chủ.
  String genrePath(String categoryId) => '';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id là `{slug}/hoi-{n}-{slug}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `truyenkimdung.net`.
const TruyenKimDungSite kTruyenKimDungSite =
    TruyenKimDungSite(baseUrl: 'https://truyenkimdung.net');
