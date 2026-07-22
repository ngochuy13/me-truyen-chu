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

  /// Khôi phục phiên đã lưu **của nguồn đang chọn** (gọi lúc khởi động và mỗi
  /// lần đổi nguồn).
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
      notifyListeners();
    } on ApiException {
      // Token hết hạn/không hợp lệ và không làm mới được -> xoá phiên.
      await logout();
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
