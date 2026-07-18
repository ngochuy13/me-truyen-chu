/// Cấu hình toàn cục cho app.
///
/// [readingToken] và [userId] dùng cho trang "Đang đọc" (API cần đăng nhập).
/// Token metruyencv có hạn sử dụng — nếu trang Đang đọc báo lỗi 401,
/// hãy lấy token mới từ trình duyệt (tab Network, header `authorization`).
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = 'https://backend.metruyencv.com/api';

  /// Bearer token của tài khoản (chỉ cần cho trang "Đang đọc").
  static const String readingToken =
      '7447192|Wdc8rd21klLemWDjgLfT12anKyfRH8Dna2lUZ7f5';

  /// User id tương ứng với token ở trên.
  static const int userId = 1027586;

  static bool get hasReadingCredentials =>
      readingToken.isNotEmpty && userId > 0;

  static const String siteUrl = 'https://metruyencv.com';

  /// URL trang đọc chính thức của một chương.
  static String chapterUrl(String slug, int index) =>
      '$siteUrl/truyen/$slug/chuong-$index';
}
