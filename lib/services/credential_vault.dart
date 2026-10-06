import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'source/novel_source.dart';

/// Nơi giữ mật khẩu đăng nhập theo từng nguồn, để phiên chết thì app tự đăng
/// nhập lại thay vì bắt người dùng gõ lại.
///
/// Chỉ bật trên **macOS**: iOS/Android đã có Keychain/Autofill của hệ điều hành
/// hỏi "lưu mật khẩu?" (xem `TextInput.finishAutofillContext` trong
/// `LoginForm`). Engine Flutter macOS thì không xử lý lệnh đó và cũng không
/// hiện gợi ý mật khẩu, nên trên Mac hệ điều hành không bao giờ giữ hộ được.
abstract interface class CredentialVault {
  /// Bản đúng cho nền tảng đang chạy: macOS dùng Keychain, còn lại thì không
  /// lưu gì.
  factory CredentialVault.forPlatform() =>
      !kIsWeb && Platform.isMacOS ? KeychainVault() : const NoCredentialVault();

  Future<String?> password(NovelSource source);
  Future<void> savePassword(NovelSource source, String password);
  Future<void> forget(NovelSource source);
}

/// Không lưu gì — mặc định cho nền tảng đã có trình quản lý mật khẩu riêng
/// (và cho test).
class NoCredentialVault implements CredentialVault {
  const NoCredentialVault();

  @override
  Future<String?> password(NovelSource source) async => null;
  @override
  Future<void> savePassword(NovelSource source, String password) async {}
  @override
  Future<void> forget(NovelSource source) async {}
}

/// Mật khẩu nằm trong Keychain đăng nhập của macOS.
///
/// Dùng keychain kiểu cũ (`usesDataProtectionKeychain: false`): bản Mac đang
/// ký ad-hoc, không có team nên không khai được `keychain-access-groups` mà
/// keychain kiểu mới đòi — thiếu entitlement đó thì ghi "thành công" nhưng
/// không có gì được lưu.
///
/// Keychain là chỗ dễ hỏng (người dùng bấm từ chối, ACL lệch sau khi build
/// lại): lỗi ở đây chỉ làm mất tiện ích tự đăng nhập, nên nuốt lỗi và coi như
/// chưa lưu, không bao giờ chặn luồng đăng nhập.
class KeychainVault implements CredentialVault {
  KeychainVault()
    : _storage = const FlutterSecureStorage(
        mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      );

  final FlutterSecureStorage _storage;

  String _key(NovelSource s) => 'login_password_${s.id}';

  @override
  Future<String?> password(NovelSource source) =>
      _guard(() => _storage.read(key: _key(source)));

  @override
  Future<void> savePassword(NovelSource source, String password) =>
      _guard(() => _storage.write(key: _key(source), value: password));

  @override
  Future<void> forget(NovelSource source) =>
      _guard(() => _storage.delete(key: _key(source)));

  Future<T?> _guard<T>(Future<T?> Function() op) async {
    try {
      return await op();
    } catch (e) {
      debugPrint('Keychain lỗi, bỏ qua: $e');
      return null;
    }
  }
}
