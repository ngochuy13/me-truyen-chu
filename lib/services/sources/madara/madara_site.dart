import '../../api_types.dart';

/// Cấu hình một nguồn WordPress theme **Madara** (wp-manga) — nguồn cùng nền
/// tảng, chỉ khác nhau ở prefix slug, đường thể loại/tác giả, cơ chế tìm kiếm.
///
/// Engine dùng chung [`MadaraParser`](madara_parser.dart) + [`MadaraBackend`]
/// (madara_backend.dart) đọc toàn bộ cấu hình này, nên thêm một nguồn Madara
/// mới = khai một `MadaraSite` + một `NovelSource` — không phải viết lại parser.
class MadaraSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  /// Tiền tố trong đường dẫn chi tiết truyện: `/manga/{slug}/` (truyendichfree)
  /// hay `/truyen/{slug}/` (truyenchu.net, truyenngontinhhay).
  final String slugPrefix;

  /// Đường thể loại: `/manga-genre/{slug}/` (truyendichfree) hay
  /// `/the-loai/{slug}/` (truyenchu.net, truyenngontinhhay).
  final String genreBase;

  /// Đường tác giả: `/manga-author/{slug}/` (truyendichfree) hay
  /// `/tac-gia/{slug}/` (truyenchu.net).
  final String authorBase;

  /// Tìm kiếm có cần thêm `&post_type=wp-manga` để ra manga (không phải bài
  /// blog) hay không — truyendichfree cần, truyenchu.net không.
  final bool searchNeedsPostType;

  /// Trạng thái site đang ra dùng chữ gì. Madara trả tiếng Anh (`OnGoing`,
  /// `Ongoing`) — map sang trạng thái Việt của app.
  final Set<String> ongoingStatus;

  const MadaraSite({
    required this.baseUrl,
    required this.slugPrefix,
    required this.genreBase,
    required this.authorBase,
    this.searchNeedsPostType = false,
    this.ongoingStatus = const {'OnGoing', 'Ongoing', 'Đang ra'},
  });

  // ---- URL builders ----

  String pathOf(String slug) => '$slugPrefix/$slug/';
  String genrePath(String slug) => '$genreBase/$slug/';
  String authorPath(String slug) => '$authorBase/$slug/';

  /// Endpoint AJAX trả danh sách chương (page [t]) — gọi **POST** form rỗng.
  String ajaxChaptersPath(String slug, int t) =>
      '$slugPrefix/$slug/ajax/chapters/?t=$t';

  /// Map SortOption của app sang tham số/đường nguồn hiểu.
  ///
  /// Madara không có `?sort=` trên trang genre — thứ tự mặc định là mới cập
  /// nhật. Các cổng mới/hot/full dùng đường riêng nếu nguồn có; mặc định chỉ
  /// cam kết `latest` (mặc định) và `newest` (trang chủ mới cập nhật).
  Map<SortOption, String> get sortPaths => const {
    SortOption.latest: '', // mặc định: mới cập nhật
    SortOption.newest:
        '', // giữ mặc định — nguồn không có cổng mới riêng đáng tin
  };
}

// ---------------------------------------------------------------------------
// Các nguồn Madara cụ thể
// ---------------------------------------------------------------------------

/// `truyendichfree.com` — WordPress Madara, prefix `/manga/`.
const MadaraSite kTruyenDichFreeSite = MadaraSite(
  baseUrl: 'https://truyendichfree.com',
  slugPrefix: 'manga',
  genreBase: 'manga-genre',
  authorBase: 'manga-author',
  searchNeedsPostType: true,
);

/// `gaumeoteam.com` — nhóm dịch tiểu thuyết BL Hàn, Madara cùng khuôn với
/// truyendichfree. Khác chuẩn: tên chương trong AJAX xuống dòng sau `<li>`, link
/// chương sau là `<a href class="btn next_page">`, có chương tách phần
/// (`chuong-188-2`) — parser đã chịu cả ba.
const MadaraSite kGauMeoTeamSite = MadaraSite(
  baseUrl: 'https://gaumeoteam.com',
  slugPrefix: 'manga',
  genreBase: 'manga-genre',
  authorBase: 'manga-author',
  searchNeedsPostType: true,
);

/// `truyenchu.net` — WordPress Madara, prefix `/truyen/`.
const MadaraSite kTruyenChuNetSite = MadaraSite(
  baseUrl: 'https://truyenchu.net',
  slugPrefix: 'truyen',
  genreBase: 'the-loai',
  authorBase: 'tac-gia',
);

/// `truyenngontinhhay.net` — WordPress Madara, prefix `/truyen/`.
const MadaraSite kTruyenNgontinhHaySite = MadaraSite(
  baseUrl: 'https://truyenngontinhhay.net',
  slugPrefix: 'truyen',
  genreBase: 'the-loai',
  authorBase: 'tac-gia',
);

/// `truyenhaynhat.com` — WordPress Madara, prefix `/truyen/`. Đường thể loại
/// là `/theloai/{slug}/` (không gạch nối) và tác giả là `/tacgia/{slug}/` —
/// khác khuôn '/the-loai/' + '/tac-gia/' thường gặp, parser đã mở rộng chấp cả
/// hai. Tìm kiếm cần `&post_type=wp-manga` để ra truyện (không phải bài blog).
const MadaraSite kTruyenHayNhatSite = MadaraSite(
  baseUrl: 'https://truyenhaynhat.com',
  slugPrefix: 'truyen',
  genreBase: 'theloai',
  authorBase: 'tacgia',
  searchNeedsPostType: true,
);
