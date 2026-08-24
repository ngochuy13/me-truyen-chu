import '../../api_types.dart';

/// Cấu hình nguồn **Truyện Full Live** (`truyenfull.live`) — bản clone của
/// họ truyenfull (SSR thuần, không JS): danh sách `/danh-sach/{slug}/`, chi tiết
/// `/{slug}/`, chương `/{slug}/chuong-{n}/`, nội dung chương nằm inline SSR.
class TruyenFullLiveSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenFullLiveSite({required this.baseUrl});

  /// Trang danh sách theo sort — site chỉ có nhãn "truyện mới" + "truyện hot"
  /// dưới dạng catalog; mọi sort khác đổ về dòng mới cập nhật.
  String listPath({required SortOption sort}) => switch (sort) {
        SortOption.latest || SortOption.newest => 'danh-sach/truyen-moi',
        SortOption.mostRead || SortOption.weeklyRead ||
        SortOption.topRated || SortOption.mostCommented =>
          'danh-sach/truyen-hot',
      };

  /// Trang danh sách phân trang — `trang-{n}`.
  String listPagePath({required SortOption sort, required int page}) =>
      '${listPath(sort: sort)}/trang-$page';

  /// Trang thể loại — slug thể loại, phân trang `trang-{n}`.
  String genrePath(String categoryId, {int page = 1}) => page > 1
      ? 'the-loai/$categoryId/trang-$page'
      : 'the-loai/$categoryId';

  /// Trang tìm kiếm — `?tukhoa=...` (trả danh sách HTML).
  String searchPath(String keyword, {int page = 1}) =>
      'tim-kiem?tukhoa=$keyword${page > 1 ? '&page=$page' : ''}';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => slug;

  /// Trang chương — id là `{slug}/chuong-{n}`.
  String chapterPath(String id) => id;
}

/// `truyenfull.live`.
const TruyenFullLiveSite kTruyenFullLiveSite = TruyenFullLiveSite(
  baseUrl: 'https://truyenfull.live',
);
