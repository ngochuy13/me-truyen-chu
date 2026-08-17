import '../../api_types.dart';

/// Cấu hình nguồn **MTruyen** (`mtruyen.net`) — site Next.js/tRPC render phía
/// server, **không** phải WordPress Madara. Danh sách cào HTML, danh sách chương
/// lấy qua endpoint tRPC `chapter.listByStory` (bắt buộc có số `storyId` số học,
/// tối đa `pageSize=200` chương / lần).
class MtruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const MtruyenSite({required this.baseUrl});

  /// Trang danh sách mọi truyện — kiểu sắp xếp là tham số `?sort=`.
  String listPath() => 'tat-ca';

  /// Tham số `sort` cho từng [SortOption] — site nhận `updated/newest/views`.
  String sortParam(SortOption sort) => switch (sort) {
        SortOption.newest => 'newest',
        SortOption.mostRead || SortOption.weeklyRead ||
        SortOption.topRated || SortOption.mostCommented =>
          'views',
        SortOption.latest => 'updated',
      };

  /// Trang một thể loại — id thể loại chính là slug (`/the-loai/{slug}`).
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang chi tiết truyện — id truyện là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id chương là path `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';

  /// Endpoint tRPC trả danh sách chương (page 1-based, tối đa 200 chương/lần).
  String chapterListPath(int storyId, int page) =>
      'api/trpc/chapter.listByStory?input=${Uri.encodeQueryComponent(
        _trpcInput(storyId, page),
      )}';

  String _trpcInput(int storyId, int page) =>
      '{"json":{"storyId":$storyId,"page":$page,"sort":"asc","pageSize":200}}';
}

/// `mtruyen.net`.
const MtruyenSite kMtruyenSite = MtruyenSite(baseUrl: 'https://mtruyen.net');
