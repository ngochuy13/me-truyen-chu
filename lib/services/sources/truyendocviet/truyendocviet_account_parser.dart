import '../../json.dart';

/// Bóc **thành viên đang đăng nhập** của Truyện Đọc Việt từ
/// `window.__INITIAL_DATA__` (đã qua `TruyenDocVietParser.extractInitialData`).
///
/// Tách khỏi parser truyện/chương: chỉ luồng tài khoản (đăng nhập trên web)
/// dùng tới.
class TruyenDocVietAccountParser {
  const TruyenDocVietAccountParser();

  /// Thành viên đang đăng nhập — trang SSR nào cũng nhúng `CurrentMember` khi
  /// cookie `member_access_token` còn sống; khách thì không có khoá này -> rỗng.
  ///
  /// `CurrentMember` **không có `_id`** (xác minh với phiên thật): khoá là
  /// `username`, kèm `email`, `display_name`, `isVip`, `vip_expire`… và không
  /// có ảnh đại diện.
  JsonMap member(JsonMap initial) {
    final m = initial['CurrentMember'];
    if (m is! Map) return const {};
    final email = Json.text(m['email']);
    final id = Json.text(m['username'], or: email);
    return {
      'id': id,
      'name': Json.text(m['display_name'], or: id),
      'email': email,
      // Site coi là VIP khi `isVip` mà chưa `vip_expire`.
      'isVip': Json.flag(m['isVip']) && !Json.flag(m['vip_expire']),
    };
  }
}
