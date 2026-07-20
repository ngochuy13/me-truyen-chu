/// Cấu hình toàn cục cho app.
class AppConfig {
  AppConfig._();

  // ios.lonoapp.net — host mà app "Mê Truyện Chữ" (iOS) đang gọi thật
  // (phát hiện qua sniff mitmproxy/WireGuard). Cùng backend Laravel, cùng DB,
  // bộ endpoint y hệt worker/backend.metruyencv.com.
  static const String apiBaseUrl = 'https://ios.lonoapp.net/api';
}
