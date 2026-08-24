import '../../api_types.dart';

/// Cấu hình đường dẫn của nguồn **tieuthuyet.vn** (Laravel, giao diện riêng).
///
/// Site render HTML phía server, id truyện là **slug** (vd
/// `ba-nam-sau-khi-roi-xuong-vach-nui`), chương là `/{slug}/chuong-{n}`.
/// Các trang danh sách không hiểu tham số `sort` — mỗi kiểu sắp xếp là một
/// đường dẫn riêng (`/danh-sach/...`), phân trang `?page=N` chỉ hoạt động khi
/// gửi kèm header `X-Requested-With: XMLHttpRequest`.
class TieuthuyetSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  /// Trang danh sách cho từng kiểu sắp xếp. Khai đúng những kiểu site có, rồi
  /// `SourceCapabilities.sorts` phải khớp.
  final Map<SortOption, String> lists;

  const TieuthuyetSite({required this.baseUrl, required this.lists});

  String listPath(SortOption sort) => lists[sort] ?? lists[SortOption.latest]!;

  /// Trang thể loại (category id là slug): `GET /the-loai/{slug}`.
  String categoryPath(String slug) => 'the-loai/$slug';

  /// Trang chi tiết truyện — id là slug: `GET /{slug}`.
  String bookPath(String slug) => slug;

  /// Trang đọc chương: `GET /{slug}/chuong-{n}`.
  String chapterPath(String slug, int n) => '$slug/chuong-$n';

  /// Trang tác giả (dải "Cùng tác giả"): `GET /tac-gia/{slug}`.
  String authorPath(String slug) => 'tac-gia/$slug';
}

/// `tieuthuyet.vn` — Tiểu Thuyết VN.
const TieuthuyetSite kTieuthuyetSite = TieuthuyetSite(
  baseUrl: 'https://tieuthuyet.vn',
  lists: {
    SortOption.latest: 'danh-sach/truyen-moi',
    SortOption.mostRead: 'danh-sach/truyen-hot-nhat',
    SortOption.weeklyRead: 'danh-sach/truyen-doc-nhieu',
  },
);
