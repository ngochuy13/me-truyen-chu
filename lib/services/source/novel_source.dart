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

  const NovelSource({
    required this.id,
    required this.label,
    required this.host,
    required this.description,
    required this.build,
    this.capabilities = const SourceCapabilities(),
    this.googleAuth,
  });

  @override
  bool operator ==(Object other) => other is NovelSource && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
