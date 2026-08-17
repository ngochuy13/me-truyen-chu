import '../../api_types.dart';

/// Chạy **mã nguồn "truyenfull"** nhưng khác đôi chỗ so với
/// [TruyenFullSite](../../truyenfull/truyenfull_site.dart) nên cấu hình đường
/// dẫn riêng:
/// - Trang thể loại là `/truyen-{slug}/` (tiền tố `truyen-`), không phải
///   `/the-loai/{slug}/`.
/// - Đuôi URL chương là `.html`.
/// - Tìm kiếm `/tim-kiem` dùng tham số `tukhoa`.
///
/// id truyện là **path đầy đủ** (`{slug}.{số}`), chương là
/// `/{slug}/chuong-{n}.html` — giống họ truyenfull.
class TruyenFullMoiSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  /// Trang danh sách cho từng kiểu sắp xếp — mỗi thứ tự là một đường dẫn riêng.
  final Map<SortOption, String> lists;

  const TruyenFullMoiSite({required this.baseUrl, required this.lists});

  String listPath(SortOption sort) => lists[sort] ?? lists.values.first;

  /// Trang thể loại — id thể loại là slug: `GET /truyen-{slug}/`.
  String genrePath(String categoryId) => 'truyen-$categoryId';

  /// Trang chi tiết truyện — id là path `{slug}.{số}`: `GET /{id}/`.
  String bookPath(String id) => id;

  /// Trang đọc chương: `GET /{slug}/chuong-{n}.html`.
  String chapterPath(String slug, int n) => '$slug/chuong-$n.html';
}

/// `truyenfullmoi.net` — mã nguồn "truyenfull".
const TruyenFullMoiSite kTruyenFullMoiSite = TruyenFullMoiSite(
  baseUrl: 'https://truyenfullmoi.net',
  lists: {
    SortOption.latest: 'truyen-moi-cap-nhat',
    SortOption.mostRead: 'truyen-hot',
  },
);
