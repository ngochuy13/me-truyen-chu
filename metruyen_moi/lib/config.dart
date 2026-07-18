/// Cấu hình toàn cục cho app.
class AppConfig {
  AppConfig._();

  // worker.metruyencv.com — host mà app Bookhub/"Love Novel" đang dùng
  // (cùng database với backend.metruyencv.com nhưng được bảo trì tốt hơn).
  static const String apiBaseUrl = 'https://worker.metruyencv.com/api';
}
