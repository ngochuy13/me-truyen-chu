/// Cấu hình toàn cục cho app.
class AppConfig {
  AppConfig._();

  /// Backend app "Mê Truyện Chữ" (Android) — rút từ `libapp.so` của APK.
  /// Node/MongoDB, response bọc `{ statusCode, data, meta }`, khoá camelCase,
  /// id là Mongo ObjectId ở khoá `_id`. Xem `docs/api-metruyenchu-app.md`.
  static const String apiBaseUrl = 'https://api-app.metruyenchu.co/api';

  /// Backend thứ hai: metruyencv (Laravel). Kho truyện tiếng Việt riêng, mã hoá
  /// chương kiểu hash, đăng nhập Sanctum, có lọc giới (`filter[gender]`). Cùng
  /// backend với ios/android/api.lonoapp.net — đổi host thoải mái. Xem `docs/api.md`.
  static const String lonoBaseUrl = 'https://worker.metruyencv.com/api';

  /// Trang web đọc truyện (mở ngoài app nếu cần).
  static const String webBaseUrl = 'https://metruyenchu.co';

  /// Firebase Web API key của app (public client key — nằm sẵn trong APK).
  /// Dùng cho đăng nhập/đăng ký qua Identity Toolkit REST (không cần Firebase
  /// SDK). Backend xác thực idToken ở `/api/auth/verify`.
  static const String firebaseApiKey =
      '***REMOVED_API_KEY***';
}
