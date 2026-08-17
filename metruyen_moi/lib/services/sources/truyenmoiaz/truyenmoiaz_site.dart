import '../../api_types.dart';

/// Cấu hình đường dẫn của nguồn **truyenmoiaz.com** (WordPress theme tự chế,
/// dòng "truyengirl/mangaaz"). id truyện là **slug** (vd `toi-cuu-anh`,
/// danh sách trỏ `/{slug}/`), chương là `/{slug}/chuong-{n}/`.
///
/// Danh sách và thể loại đều theo khuôn `/the-loai/{slug}/...` với phân trang
/// dạng `/page/{n}/`. Tìm kiếm dùng `/?s={keyword}` của WordPress.
class TruyenMoaZSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenMoaZSite({required this.baseUrl});

  /// Trang danh sách theo kiểu sắp xếp — nhất quán "mới cập nhật"
  /// (`/moi-cap-nhat/` có `category-grid-card`); `/truyen/` chỉ là archive thể
  /// loại nên không dùng.
  String listPath(SortOption sort) => 'moi-cap-nhat';

  /// Trang thể loại (category id là slug): `GET /the-loai/{slug}/`.
  String categoryPath(String slug) => 'the-loai/$slug';

  /// Trang chi tiết truyện — id là slug: `GET /truyen/{slug}/`.
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang đọc chương: `GET /truyen/{slug}/chuong-{n}/`.
  String chapterPath(String slug, int n) => 'truyen/$slug/chuong-$n';

  /// Trang tác giả — site không có trang tác giả riêng.
  String authorPath(String slug) => 'tac-gia/$slug';
}

/// `truyenmoiaz.com` — WordPress theme tự chế.
const TruyenMoaZSite kTruyenMoaZSite = TruyenMoaZSite(
  baseUrl: 'https://truyenmoiaz.com',
);
