import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'metruyen_api.dart';
import 'prefs.dart';

/// Quản lý trạng thái đăng nhập và đồng bộ token vào [MeTruyenApi].
class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.prefs});

  final MeTruyenApi api;
  final Prefs prefs;

  AppUser? _user;
  bool _busy = false;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isBusy => _busy;

  /// Khôi phục phiên từ token đã lưu (gọi lúc khởi động).
  Future<void> restore() async {
    final token = prefs.token;
    final uid = prefs.userId;
    if (token == null || uid == null) return;
    api.authToken = token;
    api.userId = uid;
    try {
      _user = await api.fetchAccount();
      notifyListeners();
    } on ApiException {
      // Token hết hạn / không hợp lệ -> xoá phiên.
      await logout();
    }
  }

  /// Đăng nhập bằng email + mật khẩu.
  Future<void> login(String email, String password) async {
    _setBusy(true);
    try {
      final token = await api.login(email.trim(), password);
      api.authToken = token;
      final user = await api.fetchAccount();
      api.userId = user.id;
      _user = user;
      await prefs.saveSession(token, user.id);
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    api.authToken = null;
    api.userId = null;
    _user = null;
    await prefs.clearSession();
    notifyListeners();
  }

  void _setBusy(bool v) {
    _busy = v;
    notifyListeners();
  }
}
