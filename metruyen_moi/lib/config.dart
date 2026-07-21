/// Cấu hình toàn cục cho app.
class AppConfig {
  AppConfig._();

  /// Backend app "Mê Truyện Chữ" (Android) — rút từ `libapp.so` của APK.
  /// Node/MongoDB, response bọc `{ statusCode, data, meta }`, khoá camelCase,
  /// id là Mongo ObjectId ở khoá `_id`. Xem `docs/api-metruyenchu-app.md`.
  static const String apiBaseUrl = 'https://api-app.metruyenchu.co/api';

  /// Trang web đọc truyện (mở ngoài app nếu cần).
  static const String webBaseUrl = 'https://metruyenchu.co';
}
