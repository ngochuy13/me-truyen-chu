import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **truyenchu.fun** — WordPress chạy custom
/// post type `truyen` (truyện) + `chapter` (chương).
///
/// Khả năng thật của site (đã probe 2026-08):
/// - Danh sách "mới cập nhật" = trang chủ (`GET /`), phân trang `/page/{n}/`.
/// - Lọc trạng thái qua `/tinh-trang/{dang-ra|hoan-thanh|tam-dung}/`, phân trang
///   `/tinh-trang/{slug}/page/{n}/`.
/// - Lọc thể loại qua `/genre/{slug}/` — **không** phân trang (mỗi genre ít truyện,
///   `page/2` trả 404).
/// - Không có kiểu sắp xếp nào khác (mới đăng / đọc nhiều đều 404).
/// - Không có bảng xếp hạng thật → tắt cờ.
/// - Chương liệt kê hết ngay trang chi tiết truyện; đọc ở `/chapter/{chapterSlug}/`
///   (không đuôi `/` — có `/` thì 301 sang không /).
class TruyenChuFunSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenChuFunSite({required this.baseUrl});

  /// Slug trang "đã ra / hoàn thành" cho [StatusFilter].
  static const Map<StatusFilter, String> _statusSlug = {
    StatusFilter.updating: 'dang-ra',
    StatusFilter.completed: 'hoan-thanh',
  };

  /// Slug cho bộ lọc trạng thái; nguồn không có (StatusFilter.all) -> rỗng.
  static String statusSlug(StatusFilter status) =>
      _statusSlug[status] ?? '';

  String homePath(int page) => page <= 1 ? '' : 'page/$page/';

  String statusPath(String status, int page) => page <= 1
      ? 'tinh-trang/$status/'
      : 'tinh-trang/$status/page/$page/';

  /// Trang thể loại — không phân trang.
  String genrePath(String slug) => 'genre/$slug/';

  String authorPath(String slug, int page) => page <= 1
      ? 'tac-gia/$slug/'
      : 'tac-gia/$slug/page/$page/';

  /// Trang chi tiết truyện — id là slug. Canonical **không** dấu `/` cuối (có
  /// `/` thì site 301 sang không `/`).
  String bookPath(String slug) => 'truyen/$slug';

  /// Trang đọc chương — không dấu `/` cuối.
  String chapterPath(String chapterSlug) => 'chapter/$chapterSlug';
}

/// `truyenchu.fun` — Hoàng hôn trên trang sách.
const TruyenChuFunSite kTruyenChuFunSite = TruyenChuFunSite(
  baseUrl: 'https://truyenchu.fun',
);
