import '../../api_types.dart';

/// Cấu hình nguồn **MetruyenHotVN** (`metruyenhotvn.com`) — site PHP Laravel
/// với theme tự chế, KHÔNG phải WordPress Madara.
///
/// - Danh sách / thể loại / tìm kiếm: bảng `<tr>` (danh-sach & the-loai) hoặc
///   thẻ `book-item` (trang chủ / kết quả tìm kiếm), phân trang `?page=N`.
/// - Chi tiết: `<h1 class=title>` + khối `Tác giả`/`Thể loại`/`Trạng thái` +
///   mô tả sau nhãn "Thông tin chi tiết:".
/// - Danh sách chương: AJAX GET `ajax/list-chapter?story={slug}&chapter={n}`
///   trả `{html: "<select>...<option value=/{slug}/chuong-{n}/>"}` — liệt kê
///   toàn bộ chương một lần, không phân trang.
/// - Nội dung chương: khối `div.book-list.full-story.content.chapter-c`.
class MetruyenHotVNSite {
  final String baseUrl;

  const MetruyenHotVNSite({required this.baseUrl});

  /// Menu "danh sách" cho từng [SortOption] — đều có phân trang thật.
  String sortPath(SortOption sort) => switch (sort) {
        SortOption.latest => 'danh-sach/truyen-moi-cap-nhat',
        SortOption.mostRead || SortOption.weeklyRead => 'danh-sach/truyen-hot',
        SortOption.newest => 'danh-sach/truyen-moi-cap-nhat',
        SortOption.topRated => 'danh-sach/truyen-full',
        SortOption.mostCommented => 'danh-sach/ngon-tinh-hay',
      };

  /// Trang một thể loại — id thể loại chính là slug (`/the-loai/{slug}`).
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang chi tiết truyện — id truyện là slug.
  String bookPath(String slug) => slug;

  /// Trang chương — id chương là path `{slug}/chuong-{n}`.
  String chapterPath(String id) => id;
}

/// `metruyenhotvn.com`.
const MetruyenHotVNSite kMetruyenHotVNSite = MetruyenHotVNSite(
  baseUrl: 'https://metruyenhotvn.com',
);
