import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **shinigamilnteam.com** — nhóm dịch
/// light novel tự dựng site, render server thuần, tự cào HTML.
///
/// Khả năng thật của site (đã probe 2026-09):
/// - Lướt truyện chữ = `/tieu-thuyet` (≈42 bộ) + `/tu-sang-tac` (≈6 bộ tự
///   sáng tác), phân trang `/{path}/trang/{n}`, 10 thẻ `div.glitem` mỗi trang;
///   quá trang cuối trả trang **rỗng** (không lặp lại trang 1).
/// - `/truyen-tranh` là **truyện tranh** (chương toàn ảnh) — không đọc được
///   dạng chữ, và lẫn vào trang thể loại / tình trạng nên phải lọc bỏ.
/// - Thể loại `/the-loai/{Tên}` (tên tiếng Anh, có dấu cách), tình trạng
///   `/tinh-trang/{Tên}`; cùng kiểu phân trang `/trang/{n}`.
/// - Tìm kiếm `/tim-kiem` là **Google CSE** (render JS) — không cào được.
/// - Truyện: `/truyen/{id}-{slug}`; chương: `/doc-truyen/{id}-{slug}.html`.
///   Danh sách chương **đầy đủ** nằm trong trang chi tiết, chia theo tập.
class ShinigamiLnSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const ShinigamiLnSite({required this.baseUrl});

  /// Danh sách tiểu thuyết dịch — trang lướt mặc định.
  static const String novelListPath = 'tieu-thuyet';

  /// Danh sách tiểu thuyết tự sáng tác — đưa ra như một "thể loại" riêng.
  static const String originalListPath = 'tu-sang-tac';

  /// Danh sách truyện tranh — chỉ dùng để **lọc bỏ** khỏi thể loại/tình trạng.
  static const String mangaListPath = 'truyen-tranh';

  /// Trang liệt kê thể loại (`/the-loai/{Tên}`).
  static const String genreIndexPath = 'the-loai';

  /// Đường dẫn theo trang: trang 1 là gốc, từ trang 2 là `/trang/{n}`.
  ///
  /// [base] là đường dẫn **chưa mã hoá** (vd `the-loai/Slice of Life`,
  /// `tinh-trang/Đang tiến hành`) — mã hoá từng đoạn ở đây.
  String pagePath(String base, int page) {
    final encoded = base.split('/').map(Uri.encodeComponent).join('/');
    return page <= 1 ? encoded : '$encoded/trang/$page';
  }

  /// Trang tình trạng tương ứng bộ lọc, `null` = không lọc.
  static String? statusPath(StatusFilter status) => switch (status) {
    StatusFilter.all => null,
    StatusFilter.updating => 'tinh-trang/Đang tiến hành',
    StatusFilter.completed => 'tinh-trang/Đã hoàn thành',
  };

  /// Trang chi tiết truyện — id là `{id}-{slug}`.
  String bookPath(String id) => 'truyen/$id';

  /// Trang đọc chương — id là `{id}-{slug}` (không đuôi `.html`).
  String chapterPath(String id) => 'doc-truyen/$id.html';

  /// Bìa site trả đường dẫn tương đối, tên tệp có dấu cách lẫn chữ có dấu
  /// (`/anh/.../Ảnh bìa.jpg`) -> URL tuyệt đối đã mã hoá. Rỗng -> `null` để
  /// trang chi tiết còn vá bìa từ thẻ danh sách.
  String? coverUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return Uri.encodeFull('$baseUrl$url');
  }
}

/// `shinigamilnteam.com` — nhóm dịch light novel Shinigami.
const ShinigamiLnSite kShinigamiLnSite = ShinigamiLnSite(
  baseUrl: 'https://www.shinigamilnteam.com',
);
