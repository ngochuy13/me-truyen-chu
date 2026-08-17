import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **Tiệm/Hãng Truyện Chữ**
/// (`hangtruyenchu.com`) — domain hiện hành của thương hiệu "tiệm truyện chữ"
/// (tieutruyenchu.com / tieutruyenkhay.online đã tạm ngừng, DNS không resolve).
///
/// Site render HTML phía server (PHP), id sách & chương đều là **số nguyên**,
/// dùng thẳng cho URL — không cần đổi slug. Mọi endpoint có thể cào trực tiếp,
/// riêng trang chi tiết `/truyen/{id}` đã nhúng sẵn **toàn bộ** danh sách chương.
class HangTruyenChuSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const HangTruyenChuSite({required this.baseUrl});

  /// Trang danh sách / lọc / tìm kiếm: `GET /danh-sach`.
  String get listPath => 'danh-sach';

  /// Trang chi tiết truyện — id là số (`/truyen/{id}`).
  String bookPath(String id) => 'truyen/$id';

  /// Trang đọc chương — id chương là `{id}/{n}`.
  String chapterPath(String id, int n) => 'doc-truyen/$id/chuong/$n';

  /// Trang tác giả — `authorId` là tên tác giả (không phải slug).
  String authorPath(String name) => 'tac-gia/$name';

  /// Tham số `sort` site hiểu cho từng kiểu sắp xếp của app.
  static const Map<SortOption, String> sorts = {
    SortOption.latest: 'updated', // Mới cập nhật
    SortOption.newest: 'new', // Truyện mới
  };

  /// Tham số `gender` site hiểu.
  static const Map<SexFilter, String> genders = {
    SexFilter.male: 'nam',
    SexFilter.female: 'nu',
  };
}

/// `hangtruyenchu.com` — Hãng/Tiệm Truyện Chữ.
const HangTruyenChuSite kHangTruyenChuSite = HangTruyenChuSite(
  baseUrl: 'https://hangtruyenchu.com',
);
