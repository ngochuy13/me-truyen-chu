import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/credential_vault.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

import 'support/fake_backend.dart';

/// Keychain giả trong RAM.
class _MemoryVault implements CredentialVault {
  final Map<String, String> store = {};

  @override
  Future<String?> password(NovelSource source) async => store[source.id];
  @override
  Future<void> savePassword(NovelSource source, String password) async =>
      store[source.id] = password;
  @override
  Future<void> forget(NovelSource source) async => store.remove(source.id);
}

const _user = AppUser(
  id: 'uid',
  name: 'Ai đó',
  email: 'a@b.c',
  avatar: null,
  level: 1,
  rank: '',
  isPremium: false,
);
const _expired = ApiException('Hết phiên', statusCode: 401);
const _old = Session(token: 'cu', refreshToken: '', userId: 'uid');

/// Trên macOS Flutter không mời Keychain lưu mật khẩu được, nên app tự giữ và
/// tự đăng nhập lại khi phiên chết — người dùng khỏi dán mật khẩu mỗi giờ.
void main() {
  late Prefs prefs;
  late _MemoryVault vault;
  late List<String> logins;

  /// Nguồn mà token cũ ('cu') bị từ chối, token mới đăng nhập ra thì dùng
  /// được. [loginFails] giả lập rớt mạng / sai mật khẩu.
  Future<AuthController> authWith({
    bool loginFails = false,
    bool tokenAlwaysRejected = false,
    Session? saved = _old,
  }) async {
    late FakeBackend backend;
    final source = fakeSource(
      id: 'sanctum-like',
      build: () => backend = FakeBackend(
        onLogin: (email, password) async {
          logins.add('$email:$password');
          if (loginFails) throw const ApiException('Không kết nối được.');
        },
        onAccount: () async {
          final fresh = backend.authToken?.startsWith('tok-') ?? false;
          if (!fresh || tokenAlwaysRejected) throw _expired;
          return _user;
        },
      ),
    );
    if (saved != null) await prefs.saveSession(source, saved);
    final api = MeTruyenApi(source: source);
    addTearDown(api.dispose);
    return AuthController(api: api, prefs: prefs, vault: vault);
  }

  Future<void> rememberLogin(AuthController auth) async {
    await prefs.saveLoginEmail(auth.api.source, 'doc.gia@example.com');
    vault.store[auth.api.source.id] = 'bi-mat';
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
    vault = _MemoryVault();
    logins = [];
  });

  test(
    'phiên chết + có mật khẩu đã lưu -> tự đăng nhập lại, không báo hết hạn',
    () async {
      final auth = await authWith();
      await rememberLogin(auth);

      await auth.restore();

      expect(logins, ['doc.gia@example.com:bi-mat']);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.sessionExpired, isFalse);
    },
  );

  test(
    'tự đăng nhập hỏng -> báo hết hạn nhưng giữ mật khẩu để lần sau thử',
    () async {
      final auth = await authWith(loginFails: true);
      await rememberLogin(auth);

      await auth.restore();

      expect(auth.isLoggedIn, isFalse);
      expect(auth.sessionExpired, isTrue);
      expect(await auth.savedPassword(), 'bi-mat');
    },
  );

  test('mở app không còn token nhưng còn mật khẩu -> tự đăng nhập', () async {
    final auth = await authWith(saved: null);
    await rememberLogin(auth);

    await auth.restore();

    expect(auth.isLoggedIn, isTrue);
  });

  test(
    'máy chủ nhận mật khẩu mà vẫn 401 -> chỉ thử một lần, không lặp',
    () async {
      final auth = await authWith(tokenAlwaysRejected: true);
      await rememberLogin(auth);

      await auth.restore().catchError((_) {});

      expect(logins, hasLength(1));
    },
  );

  test(
    'đăng nhập tay lưu mật khẩu; tự đăng xuất thì quên mật khẩu, giữ email',
    () async {
      final auth = await authWith(saved: null);

      await auth.login(' doc.gia@example.com ', 'bi-mat');
      expect(await auth.savedPassword(), 'bi-mat');

      await auth.logout();
      expect(await auth.savedPassword(), isNull);
      expect(auth.lastEmail, 'doc.gia@example.com');
    },
  );

  test(
    'nền tảng tự giữ mật khẩu (mặc định) -> không bao giờ tự đăng nhập',
    () async {
      final source = fakeSource(
        id: 'no-vault',
        build: () => FakeBackend(onAccount: () async => throw _expired),
      );
      await prefs.saveSession(source, _old);
      await prefs.saveLoginEmail(source, 'doc.gia@example.com');
      final api = MeTruyenApi(source: source);
      addTearDown(api.dispose);
      final auth = AuthController(api: api, prefs: prefs);

      await auth.restore();

      expect(auth.sessionExpired, isTrue);
    },
  );
}
