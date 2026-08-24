import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'metruyen_api.dart';
import 'prefs.dart';

/// Quản lý trạng thái đăng nhập và đồng bộ phiên (Firebase idToken) vào
/// [MeTruyenApi]. Token làm mới được lưu lại tự động qua [MeTruyenApi.onSessionRefreshed].
class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.prefs}) {
    // idToken được làm mới ngầm -> lưu phiên mới để lần sau vẫn đăng nhập được.
    api.onSessionRefreshed = (idToken, refreshToken, uid) {
      prefs.saveSession(
        api.source,
        Session(token: idToken, refreshToken: refreshToken, userId: uid),
      );
    };
  }

  final MeTruyenApi api;
  final Prefs prefs;

  AppUser? _user;
  bool _busy = false;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isBusy => _busy;

  /// Còn token đã lưu nhưng chưa lấy được hồ sơ (mạng hỏng lúc mở app) —
  /// gọi lại [restore] khi người dùng vào màn cần đăng nhập là xong.
  bool get canRetryRestore =>
      _user == null && prefs.session(api.source) != null;

  /// Khôi phục phiên đã lưu **của nguồn đang chọn** (gọi lúc khởi động và mỗi
  /// lần đổi nguồn). Gọi lại nhiều lần được.
  Future<void> restore() async {
    final s = prefs.session(api.source);
    if (s == null) return;
    api.restoreSession(
      token: s.token,
      refreshToken: s.refreshToken,
      userId: s.userId,
    );
    try {
      _user = await api.fetchAccount();
      // Đồng bộ "Đang đọc" của nguồn này từ máy chủ về kho cục bộ chung.
      await api.syncReadings();
      notifyListeners();
    } on ApiException catch (e) {
      // CHỈ xoá phiên khi máy chủ thật sự từ chối token — lúc đó lớp HTTP đã
      // thử làm mới token và thất bại rồi. Mất mạng, máy chủ 500 hay quá hạn
      // chờ mà cũng xoá thì người dùng bị đăng xuất oan, phải gõ lại mật khẩu
      // dù token vẫn còn dùng tốt.
      if (e.statusCode == 401) {
        await logout();
        return;
      }
      notifyListeners();
    }
  }

  /// Gọi khi vừa đổi nguồn: xoá phiên cũ trên UI rồi khôi phục phiên đã lưu
  /// của nguồn mới (nếu có).
  Future<void> reloadForSource() async {
    _user = null;
    notifyListeners();
    await restore();
  }

  /// Đăng nhập bằng email + mật khẩu.
  Future<void> login(String email, String password) =>
      _authenticate(() => api.login(email.trim(), password));

  /// Đăng ký tài khoản mới rồi đăng nhập luôn.
  Future<void> register(String email, String password) =>
      _authenticate(() => api.register(email.trim(), password));

  /// Đăng nhập bằng token lấy sẵn (luồng OAuth Google): nạp token vào client,
  /// lấy hồ sơ rồi lưu phiên như đăng nhập thường. `refreshToken` rỗng vì JWT
  /// không có refresh — hết hạn thì 401 sẽ đăng xuất.
  Future<void> loginWithToken(String token) async {
    _setBusy(true);
    try {
      api.restoreSession(token: token, refreshToken: '', userId: '');
      final user = await api.fetchAccount();
      api.userId = user.id;
      _user = user;
      await prefs.saveSession(
        api.source,
        Session(token: token, refreshToken: '', userId: user.id),
      );
      await api.syncReadings();
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _authenticate(Future<void> Function() action) async {
    _setBusy(true);
    try {
      await action();
      final user = await api.fetchAccount();
      api.userId = user.id;
      _user = user;
      await prefs.saveSession(
        api.source,
        Session(
          token: api.authToken!,
          refreshToken: api.refreshToken ?? '',
          userId: user.id,
        ),
      );
      await api.syncReadings();
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    api.authToken = null;
    api.refreshToken = null;
    api.userId = null;
    _user = null;
    await prefs.clearSession(api.source);
    notifyListeners();
  }

  void _setBusy(bool v) {
    _busy = v;
    notifyListeners();
  }
}
