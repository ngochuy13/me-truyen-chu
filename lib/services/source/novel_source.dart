import '../novel_backend.dart';
import 'source_capabilities.dart';

/// Cấu hình đăng nhập Google kiểu **redirect web**: app mở [authUrl] trong
/// WebView, người dùng đăng nhập Google, máy chủ redirect về một URL thuộc
/// [successHost] kèm token ở query [tokenParam]. App tóm token đó làm phiên.
///
/// Dùng cho nguồn mà backend chỉ có luồng OAuth redirect (không có endpoint
/// nhận Google token trực tiếp).
class GoogleAuthConfig {
  final String authUrl;
  final String successHost;
  final String tokenParam;

  const GoogleAuthConfig({
    required this.authUrl,
    required this.successHost,
    this.tokenParam = 'token',
  });
}

/// Cấu hình đăng nhập **ngay trên trang web của nguồn**: app mở [loginUrl]
/// trong WebView, người dùng tự đăng nhập (kể cả captcha), rồi app lấy cookie
/// phiên của host đó làm token.
///
/// Dùng cho nguồn giữ phiên bằng cookie mà API đăng nhập lại bắt captcha —
/// app không tự gọi API đó được, nên cũng không hiện ô email/mật khẩu.
class WebLoginConfig {
  final String loginUrl;

  /// Tên cookie phiên thật sự (vd `member_access_token`) — chỉ lấy cookie này
  /// làm token, không kéo cả jar (`_ga`, `sid`...) vào header `Cookie`.
  ///
  /// Rỗng = nguồn không chỉ ra, giữ hành vi cũ: lấy mọi cookie không rỗng tên.
  final String sessionCookieName;

  /// Đường dẫn còn thuộc luồng đăng nhập (đăng nhập, đăng ký, quên mật khẩu).
  /// WebView rời khỏi các trang này là coi như đăng nhập xong.
  final List<String> authPaths;

  const WebLoginConfig({
    required this.loginUrl,
    required this.authPaths,
    this.sessionCookieName = '',
  });

  Uri get loginUri => Uri.parse(loginUrl);

  /// WebView đã rời luồng đăng nhập: vẫn ở site của nguồn (bỏ qua `www.`)
  /// nhưng không còn ở trang nào trong [authPaths].
  bool isDone(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || _bareHost(uri.host) != _bareHost(loginUri.host)) {
      return false;
    }
    final path = _trimPath(uri.path);
    return !authPaths.map(_trimPath).contains(path);
  }

  /// Bỏ dấu `/` cuối để `/dang-nhap.html/` vẫn khớp `/dang-nhap.html`.
  static String _trimPath(String p) {
    var s = p;
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  static String _bareHost(String host) =>
      host.startsWith('www.') ? host.substring(4) : host;
}

/// Mô tả một nguồn truyện: nhãn hiển thị, khả năng, và cách dựng client.
///
/// Là **hằng số** nên UI đọc được nhãn/khả năng của mọi nguồn mà không phải
/// khởi tạo client nào. Thêm nguồn = khai một [NovelSource] cạnh client của nó
/// rồi thêm vào `SourceRegistry.all`.
class NovelSource {
  /// Khoá bền, dùng làm khoá lưu (phiên đăng nhập, nguồn đang chọn).
  /// **Không đổi** sau khi phát hành, đổi là người dùng mất phiên.
  final String id;

  /// Tên hiển thị trong bộ chọn nguồn.
  final String label;

  /// Host API — hiện dưới nhãn cho người dùng biết đang lấy dữ liệu ở đâu.
  final String host;

  /// Mô tả ngắn nội dung nguồn.
  final String description;

  final SourceCapabilities capabilities;

  /// Dựng client mới. Facade gọi mỗi lần đổi nguồn.
  final NovelBackend Function() build;

  /// Có đăng nhập Google (luồng redirect web) hay không. `null` = không có ->
  /// màn Tài khoản ẩn nút "Đăng nhập bằng Google".
  final GoogleAuthConfig? googleAuth;

  /// Có đăng nhập trên trang web của nguồn hay không. Khác `null` -> màn Tài
  /// khoản thay biểu mẫu email/mật khẩu bằng nút "Đăng nhập trên web".
  final WebLoginConfig? webLogin;

  const NovelSource({
    required this.id,
    required this.label,
    required this.host,
    required this.description,
    required this.build,
    this.capabilities = const SourceCapabilities(),
    this.googleAuth,
    this.webLogin,
  });

  @override
  bool operator ==(Object other) => other is NovelSource && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
