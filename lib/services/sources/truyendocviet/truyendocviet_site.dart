import '../../source/novel_source.dart';

/// Cấu hình & cách dựng URL của nguồn **Truyện Đọc Việt** (`truyendocviet.shop`).
///
/// Đây là nguồn **hybrid**: phần danh sách / chương / tìm kiếm là JSON API
/// (.NET, envelope `IsError`/`Data`), còn chi tiết truyện và nội dung chương là
/// trang SSR nhúng `window.__INITIAL_DATA__`. Backend phối cả hai đường đó.
///
/// ⚠️ Site chặn user-agent lạ trên trang chương (403 "Suspicious User-Agent"),
/// nên mọi request — kể cả API — đi với header user-agent trình duyệt.
class TruyenDocVietSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const TruyenDocVietSite({required this.baseUrl});

  // ----- JSON API -----

  /// Danh sách / lọc truyện: `GET /api/v1/books/filter`.
  String get filterPath => 'api/v1/books/filter';

  /// Danh sách chương theo sách (numeric id): `POST /api/v1/chapters/listByBook`.
  String get chaptersPath => 'api/v1/chapters/listByBook';

  /// Tìm kiếm: `POST /api/v1/books/search` body `{search: keyword}`.
  String get searchPath => 'api/v1/books/search';

  // ----- Trang SSR (nhúng `window.__INITIAL_DATA__`) -----

  /// Trang chủ — nguồn lấy danh sách thể loại (`Categories`).
  String get homePath => '';

  /// Trang chi tiết truyện — id là slug (`/doc-truyen/{slug}.html`).
  String bookPath(String slug) => 'doc-truyen/$slug.html';

  /// Trang đọc chương — id chương là `{slug}/{chapterId}`.
  String chapterPath(String slug, String chapterId) =>
      'doc-truyen/$slug/read/$chapterId.html';

  /// Bìa trả **tương đối** (`/uploads/...`) → gắn gốc site thành URL đủ.
  String absolute(String path) =>
      path.startsWith('http') ? path : '$baseUrl$path';
}

const String _kBaseUrl = 'https://truyendocviet.shop';

/// `truyendocviet.shop` (Truyện Đọc Việt — sách nói + truyện chữ).
const TruyenDocVietSite kTruyenDocVietSite = TruyenDocVietSite(
  baseUrl: _kBaseUrl,
);

/// API đăng nhập bắt reCaptcha -> đăng nhập trên trang web, lấy cookie phiên.
/// Đăng ký / quên mật khẩu cũng nằm trong luồng đó, rời chúng là xong.
const WebLoginConfig kTruyenDocVietWebLogin = WebLoginConfig(
  loginUrl: '$_kBaseUrl/thanh-vien-dang-nhap.html',
  // Phiên đăng nhập nằm ở cookie này — không lấy cả jar (xem account parser).
  sessionCookieName: 'member_access_token',
  authPaths: [
    '/thanh-vien-dang-nhap.html',
    '/dang-ky-thanh-vien.html',
    '/quen-mat-khau.html',
  ],
);
