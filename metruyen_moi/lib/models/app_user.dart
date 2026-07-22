/// Thông tin tài khoản người dùng đã đăng nhập.
///
/// Model thuần dữ liệu — mỗi nguồn tự dịch qua `SourceMapper.user`.
class AppUser {
  final String id;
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
}
