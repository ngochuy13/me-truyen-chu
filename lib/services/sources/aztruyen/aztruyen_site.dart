/// Cấu hình & cách dựng URL của nguồn **aztruyen.top** — kho truyện sáng tác /
/// fanfiction tự đăng (bản sao kiểu Wattpad, id số), render server thuần.
///
/// Khả năng thật của site (đã probe 2026-09-30):
/// - Trang chủ có hai dải **không phân trang**: "Top Truyện Hay" và "Truyện
///   mới cập nhật" (12 thẻ mỗi dải, xoay vòng mỗi lần tải; `?page=` bị bỏ qua
///   nên chỉ dùng trang 1).
/// - Thể loại `/the-loai/{slug}/` (mặc định "Truyện hot") và `?filter=new`
///   ("Truyện mới"), phân trang `?page={n}` — 20 thẻ/trang.
/// - Tìm kiếm `/tim-kiem/{từ khoá}` (khoảng trắng = `+`), phân trang
///   `?page={n}`.
/// - Tác giả (người đăng) `/tac-gia/{tên}/` — **một trang duy nhất**, `?page=2`
///   trả 500.
/// - Truyện: `/{slug}-{id}/`; chương: `/{slug}-{id}/{slug-chương}-{idChương}/`.
///   Danh sách chương **đầy đủ** nằm ngay trong trang chi tiết.
/// - Trang không tồn tại (hết trang, sai id, không có kết quả) vẫn trả 200 với
///   tiêu đề "Trang lỗi hoặc không tồn tại" — parser coi như rỗng.
class AzTruyenSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const AzTruyenSite({required this.baseUrl});

  /// Tiêu đề dải trang chủ dùng cho lướt "mới cập nhật".
  static const String latestSection = 'Truyện mới cập nhật';

  /// Tiêu đề dải trang chủ dùng cho lướt "đọc nhiều".
  static const String hotSection = 'Top Truyện Hay';

  /// Trang chủ — nguồn cho lướt chung và danh mục thể loại.
  String homePath() => '';

  /// Trang thể loại. [newest] = `?filter=new` (mới cập nhật), ngược lại là
  /// "Truyện hot" mặc định của site.
  String categoryPath(String slug, int page, {required bool newest}) {
    final query = [if (newest) 'filter=new', if (page > 1) 'page=$page'];
    final base = 'the-loai/$slug/';
    return query.isEmpty ? base : '$base?${query.join('&')}';
  }

  /// Trang tìm kiếm — từ khoá mã hoá kiểu query (`+` cho khoảng trắng) như
  /// chính link phân trang của site.
  String searchPath(String keyword, int page) {
    final base = 'tim-kiem/${Uri.encodeQueryComponent(keyword)}';
    return page <= 1 ? base : '$base?page=$page';
  }

  /// Trang tác giả (người đăng) — không phân trang.
  String authorPath(String authorId) => 'tac-gia/$authorId/';

  /// Trang chi tiết truyện — id là `{slug}-{id}`.
  String bookPath(String id) => '$id/';

  /// Trang đọc chương — id là `{slug}-{id}/{slug-chương}-{idChương}`.
  String chapterPath(String id) => '$id/';
}

/// `aztruyen.top` — kho truyện sáng tác / fanfiction tự đăng.
const AzTruyenSite kAzTruyenSite = AzTruyenSite(
  baseUrl: 'https://aztruyen.top',
);
