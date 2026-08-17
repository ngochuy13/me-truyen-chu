import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **TruyenTV** (`tvtruyen.vip` — thương hiệu
/// truyentv, `truyentv.com` 301 sang đây). Site render HTML phía server, không
/// có API đọc — chỉ riêng endpoint `/chapter-list` trả JSON để nhảy chương.
///
/// Danh sách truyện là **một path cho mỗi kiểu sắp xếp**, không nhận tham số
/// `sort`: `/the-loai/tat-ca/{kiểu}.html` (mới cập nhật, hot, full, vip…).
/// Khai đúng những kiểu site có, rồi `SourceCapabilities.sorts` phải khớp.
class TruyenTvSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  /// Trang danh sách cho từng kiểu sắp xếp.
  final Map<SortOption, String> lists;

  const TruyenTvSite({required this.baseUrl, required this.lists});

  /// `/the-loai/tat-ca/{kiểu}.html`.
  String listPath(SortOption sort) =>
      'the-loai/tat-ca/${lists[sort] ?? lists.values.first}.html';

  /// Trang một thể loại — id thể loại chính là slug (`/the-loai/{slug}.html`).
  String genrePath(String categoryId) => 'the-loai/$categoryId.html';

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => '$slug.html';

  /// Trang chương — id chương là path `{slug}/chuong-{n}`.
  String chapterPath(String id) => id;
}

/// `tvtruyen.vip` (TruyenTV). Site có hai cổng xếp hàng chắc chắn: mới cập nhật
/// (`truyen-moi`) và hot (`truyen-hot`). Không có trang "mới đăng" riêng.
const TruyenTvSite kTruyenTvSite = TruyenTvSite(
  baseUrl: 'https://www.tvtruyen.vip',
  lists: {
    SortOption.latest: 'truyen-moi',
    SortOption.mostRead: 'truyen-hot',
  },
);
