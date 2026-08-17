import '../../api_types.dart';

/// Cấu hình nguồn **Etruyen** (`etruyen.online`) — site truyện chữ SSR tự cào
/// HTML, **không** phải Madara/TruyenFull-vbook: không có `itemprop` microdata
/// nhưng trả về hẳn slug truyện, đường chương `/chuong-{n}`, thể loại
/// `/the-loai/{slug}` và nội dung trong `<div class="content-chapter">`.
class EtruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const EtruyenSite({required this.baseUrl});

  /// Trang danh sách — sort là segment (`all/new/hot/full/...`), phân trang
  /// `?page` (để [SourceHttp.get] đưa `page` vào query map).
  String listPath({required String sort}) => 'danh-sach/$sort';

  /// Tham số sort từng [SortOption] — site nhận `all`/`new`/`hot`.
  String sortParam(SortOption sort) => switch (sort) {
        SortOption.latest => 'all',
        SortOption.newest => 'new',
        SortOption.mostRead || SortOption.weeklyRead ||
        SortOption.topRated || SortOption.mostCommented =>
          'hot',
      };

  /// Trang thể loại — id là slug.
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang tìm kiếm — `q` đi qua query map ([SourceHttp.get] sinh `?q=...`).
  String searchPath() => 'tim-kiem';

  /// Trang chi tiết truyện — id truyện là slug.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang chương — id chương là path `{slug}/chuong-{n}`.
  String chapterPath(String id) => 'truyen/$id';
}

/// `etruyen.online`.
const EtruyenSite kEtruyenSite = EtruyenSite(baseUrl: 'https://etruyen.online');
