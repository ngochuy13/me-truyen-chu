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

  // ----- Đồng bộ nhiều máy (project Firebase riêng của app) -----
  //
  // KHÔNG dùng chung [firebaseApiKey] ở trên: đó là project của nguồn
  // metruyenchu, app không có quyền ghi Firestore của họ. Đây là project riêng,
  // chỉ chứa duy nhất collection `sync` với các blob đã mã hoá.
  //
  // Web API key của Firebase là **public theo thiết kế** (nằm sẵn trong mọi bản
  // build). Cái giữ an toàn là Firestore Rules + độ dài mã đồng bộ, không phải
  // việc giấu key. Xem `docs/dong-bo-khong-can-be.md`.

  /// Web API key của project đồng bộ (Identity Toolkit + Firestore REST).
  static const String syncApiKey = 'AIzaSyDMhdI4N-Bl7ZqjukfqmVu0YcbzgD2bBPA';

  /// Project id — nằm trong URL Firestore REST.
  static const String syncProjectId = 'me-truyen-chu';
}
