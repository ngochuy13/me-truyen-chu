import 'credential_vault.dart';
import 'prefs.dart';
import 'source/novel_source.dart';

typedef LoginCredentials = ({String email, String password});

/// Thông tin đăng nhập đã nhớ của từng nguồn: email nằm trong [Prefs] (mọi
/// nền tảng, để điền sẵn form), mật khẩu nằm trong [CredentialVault] (chỉ nơi
/// hệ điều hành không tự giữ hộ — xem [CredentialVault.forPlatform]).
class SavedLogin {
  SavedLogin({required this.prefs, required this.vault});

  final Prefs prefs;
  final CredentialVault vault;

  /// Tự đăng nhập lại tối đa một lần mỗi khoảng này. Chặn vòng lặp khi máy chủ
  /// nhận mật khẩu nhưng request ngay sau vẫn trả 401: hết hạn → đăng nhập →
  /// 401 → hết hạn → …
  static const autoLoginCooldown = Duration(minutes: 1);
  DateTime? _lastAutoLogin;

  String? email(NovelSource source) => prefs.loginEmail(source);

  Future<String?> password(NovelSource source) => vault.password(source);

  /// Đăng nhập thành công: nhớ email, và mật khẩu nếu nền tảng cần app giữ hộ.
  Future<void> remember(
    NovelSource source, {
    required String email,
    String? password,
  }) async {
    await prefs.saveLoginEmail(source, email);
    if (password != null) await vault.savePassword(source, password);
  }

  /// Người dùng tự đăng xuất: bỏ mật khẩu để app không tự đăng nhập lại sau
  /// lưng họ. Email vẫn giữ để lần sau điền sẵn.
  Future<void> forgetPassword(NovelSource source) => vault.forget(source);

  /// Email + mật khẩu để tự đăng nhập lại, hoặc `null` khi chưa lưu đủ hay vừa
  /// thử cách đây chưa tới [autoLoginCooldown].
  Future<LoginCredentials?> forAutoLogin(NovelSource source) async {
    final mail = email(source);
    if (mail == null || mail.isEmpty) return null;
    final last = _lastAutoLogin;
    if (last != null && DateTime.now().difference(last) < autoLoginCooldown) {
      return null;
    }
    final pass = await vault.password(source);
    if (pass == null || pass.isEmpty) return null;
    _lastAutoLogin = DateTime.now();
    return (email: mail, password: pass);
  }
}
