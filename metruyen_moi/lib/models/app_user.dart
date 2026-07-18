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
      avatar: json['avatar']?.toString(),
      level: (json['level'] as num?)?.toInt() ?? 0,
      rank: json['rank']?.toString() ?? '',
      isPremium: json['expire_premium_at'] != null,
    );
  }
}
