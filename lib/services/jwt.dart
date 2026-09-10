import 'dart:convert';

/// Đọc claim `exp` của một JWT — **không** xác minh chữ ký.
///
/// App không kiểm chứng token (máy chủ mới có khoá), chỉ cần biết *khi nào nó
/// chết* để làm mới trước, thay vì đợi ăn 401 rồi đá người dùng ra màn đăng
/// nhập. Token đục không phải JWT (Laravel Sanctum) trả `null` — không đoán
/// được thì đừng đoán.
///
/// Trả `null` cho mọi thứ không phân tích nổi: token hỏng chỉ nên làm mất tính
/// năng "báo trước", không được làm sập app.
DateTime? jwtExpiry(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final raw = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    final payload = jsonDecode(raw);
    if (payload is! Map) return null;
    final exp = payload['exp'];
    if (exp is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
  } catch (_) {
    return null;
  }
}
