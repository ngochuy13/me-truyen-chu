/// Cấu hình toàn cục cho app.
class AppConfig {
  AppConfig._();

  // Base URL của từng nguồn nằm ngay trong `services/sources/<nguồn>/` — thêm
  // nguồn mới không phải đụng file này.

  /// Trang web đọc truyện (mở ngoài app nếu cần).
  static const String webBaseUrl = 'https://metruyenchu.co';

  /// Firebase Web API key của app (public client key — nằm sẵn trong APK).
  /// Dùng cho đăng nhập/đăng ký qua Identity Toolkit REST (không cần Firebase
  /// SDK). Backend xác thực idToken ở `/api/auth/verify`.
  static const String firebaseApiKey =
      '***REMOVED_API_KEY***';
}
