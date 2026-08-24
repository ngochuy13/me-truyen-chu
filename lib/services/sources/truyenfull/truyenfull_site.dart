import '../../api_types.dart';

/// Khác biệt đường dẫn giữa các site **cùng chạy mã nguồn "truyenfull"**.
///
/// Khuôn HTML của chúng giống nhau tới từng `itemprop` (xem
/// `docs/nguon-truyenfull.md`), chỉ khác chỗ đặt đường dẫn — nên engine dùng
/// chung, mỗi site chỉ khai bảng này.
class TruyenFullSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  /// Trang danh sách cho từng kiểu sắp xếp. Site không nhận tham số `sort`:
  /// mỗi thứ tự là một đường dẫn riêng. Khai đúng những kiểu site có, rồi
  /// `SourceCapabilities.sorts` phải khớp.
  final Map<SortOption, String> lists;

  /// Trang thể loại ghép thành `{genrePrefix}{id thể loại}{genreSuffix}`.
  final String genrePrefix;
  final String genreSuffix;

  /// Đuôi URL trang chương: `.html` hoặc `/`.
  final String chapterSuffix;

  /// Tên tham số phân trang của tìm kiếm — `page` hay `paged`, tuỳ site.
  final String searchPageParam;

  const TruyenFullSite({
    required this.baseUrl,
    required this.lists,
    required this.chapterSuffix,
    required this.searchPageParam,
    this.genrePrefix = '',
    this.genreSuffix = '',
  });

  String listPath(SortOption sort) => lists[sort] ?? lists.values.first;

  String genrePath(String categoryId) =>
      '$genrePrefix$categoryId$genreSuffix';
}

/// `truyenhoan.com` — kế nhiệm `truyenfull.tv` (tên miền cũ 301 sang đây).
/// Trang thể loại của site **chỉ có truyện hoàn**.
const TruyenFullSite kTruyenHoanSite = TruyenFullSite(
  baseUrl: 'https://truyenhoan.com',
  lists: {
    SortOption.latest: 'truyen-moi-cap-nhat',
    SortOption.newest: 'truyen-moi-dang',
    SortOption.mostRead: 'truyen-hot',
  },
  genreSuffix: '/hoan',
  chapterSuffix: '.html',
  searchPageParam: 'paged',
);

/// `truyenfull.live` — kho lớn nhất còn sống của dòng truyenfull
/// (xem `docs/nguon-vbook.md`). Không có trang "mới đăng" riêng.
const TruyenFullSite kTruyenFullSite = TruyenFullSite(
  baseUrl: 'https://truyenfull.live',
  lists: {
    SortOption.latest: 'danh-sach/truyen-moi',
    SortOption.mostRead: 'danh-sach/truyen-hot',
  },
  genrePrefix: 'the-loai/',
  chapterSuffix: '/',
  searchPageParam: 'page',
);

/// `truyenfull.win` — clone cùng mã nguồn truyenfull, SSR thuần, mục lục đầy
/// đủ một trang; tới chương mới nhất ngay từ card danh sách.
const TruyenFullSite kTruyenFullWinSite = TruyenFullSite(
  baseUrl: 'https://truyenfull.win',
  lists: {
    SortOption.latest: 'danh-sach/truyen-moi',
    SortOption.mostRead: 'danh-sach/truyen-hot',
  },
  genrePrefix: 'the-loai/',
  chapterSuffix: '/',
  searchPageParam: 'page',
);
