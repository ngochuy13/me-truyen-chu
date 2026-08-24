import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **yeutruyen.me** — WordPress theme
/// tự chế (UIkit/yootheme + child-theme `pntoday`), KHÔNG phải Madara nên không
/// dùng được engine chung; parser riêng trong `yeutruyen_parser.dart`.
///
/// Site render HTML phía server, không có API đọc. Danh sách truyện là một
/// path riêng cho mỗi kiểu sắp xếp, không nhận tham số `sort`:
/// `/moi-cap-nhat/` (mới cập nhật), `/moi-nhat/` (mới đăng),
/// `/xem-nhieu/` (đọc nhiều). Phân trang bằng **đoạn đường dẫn** `/page/{n}/`.
class YeuTruyenSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  /// Trang danh sách cho từng kiểu sắp xếp.
  final Map<SortOption, String> lists;

  const YeuTruyenSite({required this.baseUrl, required this.lists});

  /// `/the-loai/{slug}/page/{n}/` — id thể loại chính là slug
  /// (`/co-dai/`, `/ngon-tinh/`...).
  String genrePath(String slug, int page) =>
      page > 1 ? 'the-loai/$slug/page/$page/' : 'the-loai/$slug/';

  /// Trang danh sách theo kiểu sắp xếp.
  String listPath(SortOption sort, int page) {
    final base = lists[sort] ?? lists.values.first;
    return page > 1 ? '$base/page/$page/' : '$base/';
  }

  /// Trang chi tiết truyện — id là slug.
  String bookPath(String slug) => '$slug/';

  /// Trang chương — id chương là path `{slug}/chuong-{n}`.
  String chapterPath(String id) => id;
}

/// `yeutruyen.me` — interface thương hiệu yeutruyen (title báo `.net`). Site có
/// ba cổng sắp xếp chắc chắn: mới cập nhật, mới đăng, đọc nhiều.
const YeuTruyenSite kYeuTruyenSite = YeuTruyenSite(
  baseUrl: 'https://yeutruyen.me',
  lists: {
    SortOption.latest: 'moi-cap-nhat',
    SortOption.newest: 'moi-nhat',
    SortOption.mostRead: 'xem-nhieu',
  },
);
