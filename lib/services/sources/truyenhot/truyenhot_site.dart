import '../../api_types.dart';

/// Cấu hình nguồn **TruyệnHot** (`truyenhot.net`) — site SSR tự cào HTML:
/// danh sách `.sl-card`, chi tiết `story-detail`, chương `/truyen/{slug}/chuong-{n}`
/// (nội dung nằm ở file tĩnh trên CDN, đường dẫn nhúng trong trang chương —
/// [SourceHttp.get] lấy thêm rồi [TruyenHotParser.chapterContent] bóc).
class TruyenHotSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenHotSite({required this.baseUrl});

  /// Trang danh sách theo sort. Site có `/truyen-moi` (mới cập nhật); các
  /// sort khác chưa có đường riêng nên đổ về trang chủ (đa khu vực).
  String listPath({required SortOption sort}) => switch (sort) {
        SortOption.latest => 'truyen-moi',
        SortOption.newest || SortOption.mostRead || SortOption.weeklyRead ||
        SortOption.topRated || SortOption.mostCommented =>
          '',
      };

  /// Trang thể loại — id là slug. Phân trang `?page`.
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang tìm kiếm — trả **JSON**: `?q=...`.
  String searchPath() => 'search';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `truyenhot.net`.
const TruyenHotSite kTruyenHotSite = TruyenHotSite(baseUrl: 'https://truyenhot.net');
