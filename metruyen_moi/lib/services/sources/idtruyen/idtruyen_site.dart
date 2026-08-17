import '../../api_types.dart';

/// Cấu hình nguồn **IDTruyen** (`idtruyen.com`) — WordPress (theme riêng
/// `idtruyen`, child `idtruyen-child`), render HTML phía server, không
/// JavaScript cần thiết cho nội dung.
///
/// - Danh sách: một path cho mỗi kiểu sắp xếp (`/truyen-moi-cap-nhat/`,
///   `/truyen-hot/`, `/truyen-hoan-thanh/`), mỗi trang ~23 card `comic-item`.
///   **Không có phân trang thật** — khối `.nav-pagination` rỗng (JS đổ), nên
///   mỗi path trả cố định một trang.
/// - Thể loại: `/the-loai/{slug}/` (card comic-item như danh sách).
/// - Chi tiết: khối `.info` (Tác giả/Thể loại/Nguồn/Trạng thái/Lượt xem) +
///   `<h1 itemprop="name">` + mô tả `<div itemprop="about">`.
/// - Danh sách chương: bảng `.list-chapter table.borderless` trên trang chi
///   tiết, đủ toàn bộ chương một lần (không phân trang).
/// - Nội dung chương: prose trong `<div id="chapter-c" itemprop="articleBody">`
///   (các thẻ `<p>`).
class IdtruyenSite {
  final String baseUrl;

  const IdtruyenSite({required this.baseUrl});

  /// Trang danh sách cho từng kiểu sắp xếp.
  final Map<SortOption, String> lists = const {
    SortOption.latest: 'truyen-moi-cap-nhat',
    SortOption.mostRead: 'truyen-hot',
    SortOption.topRated: 'truyen-hoan-thanh',
  };

  /// Trang một thể loại — id thể loại chính là slug.
  String genrePath(String categoryId) => 'the-loai/$categoryId';

  /// Trang chi tiết truyện — id truyện là slug.
  String bookPath(String slug) => slug;

  /// Trang chương — id chương là path `{slug}/{slug}-chuong-{n}-{tiêu đề}`.
  String chapterPath(String id) => id;
}

/// `idtruyen.com`.
const IdtruyenSite kIdtruyenSite = IdtruyenSite(
  baseUrl: 'https://idtruyen.com',
);
