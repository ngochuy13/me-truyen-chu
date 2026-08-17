/// Cấu hình & cách dựng URL của nguồn **Truyện Đọc** (`truyendoc.vn`).
///
/// Là WordPress render HTML phía server. Khả năng thật của site:
/// - **Không** có danh sách truyện SSR — màn Danh sách chỉ lấy truyện từ
///   homepage (1 lần tải), không phân trang.
/// - **Không** có tìm kiếm SSR (trả trang rỗng), `categoryFilter` chỉ lấy tên
///   thể loại từ `detail`, không lọc qua URL.
/// - Detail `/truyen/{slug}/`: đủ poster/tác giả/thể loại/trạng thái/synopsis.
/// - Chương `/xem/{slug}/{chapter-slug}/`: nội dung nằm `.post__detail__cnt`,
///   nav `previous-post-link` / `next-post-link`.
///
/// Nguồn này yếu, nhưng là kho WordPress độc lập — phù hợp bổ sung kho dự phòng.
class TruyenDocSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenDocSite({required this.baseUrl});

  /// Trang chủ — nguồn truyện duy nhất cho màn Danh sách (không phân trang).
  String get homePath => '';

  /// Trang chi tiết truyện — id là slug: `GET /truyen/{slug}/`.
  String bookPath(String slug) => 'truyen/$slug/';

  /// Trang tác giả: `GET /tac-gia/{slug}/`.
  String authorPath(String slug) => 'tac-gia/$slug/';

  /// Trang đọc chương — id chương là `{slug}/{chapterSlug}`.
  String chapterPath(String slug, String chapterSlug) =>
      'xem/$slug/$chapterSlug/';
}

/// `truyendoc.vn` — Truyện Đọc.
const TruyenDocSite kTruyenDocSite = TruyenDocSite(
  baseUrl: 'https://truyendoc.vn',
);
