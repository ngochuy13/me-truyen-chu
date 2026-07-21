/// Thông tin tài khoản người dùng đã đăng nhập.
class AppUser {
  final int id;
  final String name;
  final String email;
  final String? avatar;
  final int level;
  final String rank;
  final bool isPremium;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.avatar,
    required this.level,
    required this.rank,
    required this.isPremium,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      avatar: _avatarUrl(json['avatar']),
      level: (json['level'] as num?)?.toInt() ?? 0,
      rank: json['rank']?.toString() ?? '',
      isPremium: json['expire_premium_at'] != null,
    );
  }

  /// `avatar` có thể là chuỗi hoặc mảng nhiều kích cỡ -> lấy url dùng được.
  static String? _avatarUrl(dynamic json) {
    if (json is List) {
      for (final v in json) {
        final url = v?.toString() ?? '';
        if (url.startsWith('http')) return url;
      }
      return null;
    }
    final url = json?.toString() ?? '';
    return url.startsWith('http') ? url : null;
  }
}
