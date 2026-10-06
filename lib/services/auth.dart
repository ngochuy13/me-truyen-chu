import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'metruyen_api.dart';
import 'credential_vault.dart';
import 'prefs.dart';
import 'reading_sync_state.dart';
import 'saved_login.dart';

/// Quản lý trạng thái đăng nhập và đồng bộ phiên (Firebase idToken) vào
/// [MeTruyenApi]. Token làm mới được lưu lại tự động qua [MeTruyenApi.onSessionRefreshed].
class AuthController extends ChangeNotifier {
  AuthController({
    required this.api,
    required this.prefs,
    CredentialVault vault = const NoCredentialVault(),
  }) : _saved = SavedLogin(prefs: prefs, vault: vault) {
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
  final SavedLogin _saved;

  AppUser? _user;
  bool _busy = false;
  bool _expired = false;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isBusy => _busy;

  /// Phiên vừa **chết vì hết hạn** (khác với chưa bao giờ đăng nhập, và khác
  /// với người dùng tự bấm đăng xuất).
  ///
  /// Màn Tài khoản đọc cờ này để nói thẳng "phiên đã hết hạn, đăng nhập lại".
  /// Trước đây token chết là bị xoá lặng lẽ: người dùng chỉ thấy mình bỗng dưng
  /// đăng xuất, không lời giải thích — và tưởng app hỏng.
  bool get sessionExpired => _expired;

  /// Lượt kéo tủ "Đang đọc" từ máy chủ — chạy **nền** sau khi đăng nhập/khôi
  /// phục phiên (tủ cả nghìn bộ là cả trăm request, bắt nút đăng nhập quay cả
  /// phút là vô lý). Màn Tài khoản nghe cái này để báo tiến độ / lỗi.
  final ValueNotifier<ReadingSyncState> readingSync = ValueNotifier(
    ReadingSyncState.idle,
  );

  /// Tăng mỗi khi phiên đổi (đổi nguồn, đăng xuất): kết quả của lượt kéo cũ
  /// về muộn thì bỏ, không đè trạng thái của phiên mới.
  int _syncGen = 0;

  /// Kéo tủ truyện của nguồn đang chọn về máy. Gọi lại được (nút "Thử lại");
  /// đang chạy thì bỏ qua.
  Future<void> syncReadings() async {
    if (!api.can.readingSync || readingSync.value.isRunning) return;
    final gen = _syncGen;
    void emit(ReadingSyncState s) {
      if (gen == _syncGen) readingSync.value = s;
    }

    emit(const ReadingSyncState.running(0));
    var pulled = 0;
    try {
      final n = await api.syncReadings(
        onProgress: (n) => emit(ReadingSyncState.running(pulled = n)),
      );
      emit(ReadingSyncState.done(n));
    } on ApiException catch (e) {
      if (gen != _syncGen) return;
      if (e.statusCode == 401) {
        emit(ReadingSyncState.idle);
        await _markExpired();
        return;
      }
      // Phần đã kéo về vẫn nằm trong kho — báo kèm số để khỏi tưởng mất hết.
      emit(ReadingSyncState.failed(e.message, count: pulled));
    }
  }

  /// Còn token đã lưu nhưng chưa lấy được hồ sơ (mạng hỏng lúc mở app) —
  /// gọi lại [restore] khi người dùng vào màn cần đăng nhập là xong.
  bool get canRetryRestore =>
      _user == null && prefs.session(api.source) != null;

  /// Khôi phục phiên đã lưu **của nguồn đang chọn** (gọi lúc khởi động và mỗi
  /// lần đổi nguồn). Gọi lại nhiều lần được.
  Future<void> restore() async {
    final s = prefs.session(api.source);
    // Không còn token nhưng còn mật khẩu đã lưu: lần trước phiên chết mà tự
    // đăng nhập lại chưa được (mất mạng) — thử lại ngay lúc mở app.
    if (s == null) {
      await _autoLogin();
      return;
    }
    api.restoreSession(
      token: s.token,
      refreshToken: s.refreshToken,
      userId: s.userId,
    );
    // Làm mới **trước** khi gọi máy chủ, thay vì đợi ăn 401 giữa chừng.
    //
    // Đây là chỗ hay chết nhất trên điện thoại: iOS kill app nền liên tục nên
    // mỗi lần mở lại là một lần khôi phục phiên, và token sống một giờ thì lần
    // nào cũng rơi đúng vào cửa sổ hết hạn. Máy để bàn giữ app trong RAM cả
    // ngày nên gần như không đi qua đường này — cùng một token, mà cảm giác là
    // "trên iPhone mau hết hạn hơn hẳn".
    if (s.needsRenew && !await api.refreshSession() && s.isExpired) {
      // Hết hạn thật mà nguồn không gia hạn được (Sanctum, JWT của OAuth):
      // gọi tiếp chỉ tốn một request chắc chắn 401.
      await _markExpired();
      return;
    }
    try {
      _user = await api.fetchAccount();
      notifyListeners();
      // Đồng bộ "Đang đọc" của nguồn này từ máy chủ về kho cục bộ chung.
      unawaited(syncReadings());
    } on ApiException catch (e) {
      // CHỈ xoá phiên khi máy chủ thật sự từ chối token — lúc đó lớp HTTP đã
      // thử làm mới token và thất bại rồi. Mất mạng, máy chủ 500 hay quá hạn
      // chờ mà cũng xoá thì người dùng bị đăng xuất oan, phải gõ lại mật khẩu
      // dù token vẫn còn dùng tốt.
      if (e.statusCode == 401) {
        await _markExpired();
        return;
      }
      notifyListeners();
    }
  }

  /// Gọi khi vừa đổi nguồn: xoá phiên cũ trên UI rồi khôi phục phiên đã lưu
  /// của nguồn mới (nếu có).
  Future<void> reloadForSource() async {
    _user = null;
    _expired = false; // cờ thuộc về nguồn cũ
    _resetReadingSync();
    notifyListeners();
    await restore();
  }

  /// Email đã đăng nhập lần gần nhất **của nguồn đang chọn** — biểu mẫu đăng
  /// nhập điền sẵn ô Email từ đây. Rỗng nếu nguồn này chưa từng đăng nhập.
  String get lastEmail => _saved.email(api.source) ?? '';

  /// Mật khẩu app đang giữ hộ cho nguồn này (chỉ macOS — xem
  /// [CredentialVault.forPlatform]); `null` ở nơi hệ điều hành tự giữ.
  Future<String?> savedPassword() => _saved.password(api.source);

  /// Đăng nhập bằng email + mật khẩu.
  Future<void> login(String email, String password) {
    final e = email.trim();
    return _authenticate(
      () => api.login(e, password),
      email: e,
      password: password,
    );
  }

  /// Đăng ký tài khoản mới rồi đăng nhập luôn.
  Future<void> register(String email, String password) {
    final e = email.trim();
    return _authenticate(
      () => api.register(e, password),
      email: e,
      password: password,
    );
  }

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
      _expired = false;
      await prefs.saveSession(
        api.source,
        Session(token: token, refreshToken: '', userId: user.id),
      );
      notifyListeners();
      unawaited(syncReadings());
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _authenticate(
    Future<void> Function() action, {
    required String email,
    required String password,
  }) async {
    _setBusy(true);
    try {
      await action();
      final user = await api.fetchAccount();
      api.userId = user.id;
      _user = user;
      _expired = false;
      await prefs.saveSession(
        api.source,
        Session(
          token: api.authToken!,
          refreshToken: api.refreshToken ?? '',
          userId: user.id,
        ),
      );
      await _saved.remember(api.source, email: email, password: password);
      notifyListeners();
      unawaited(syncReadings());
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    await _saved.forgetPassword(api.source);
    await _clearSession();
    _expired = false; // tự bấm đăng xuất thì không phải "hết hạn"
    notifyListeners();
  }

  /// Phiên chết thật: máy chủ từ chối token, hoặc JWT đã quá hạn mà nguồn không
  /// gia hạn được.
  ///
  /// Vẫn xoá token (giữ lại cũng vô dụng) nhưng **giữ lý do** trong
  /// [sessionExpired] để màn Tài khoản nói được vì sao, kèm nút đăng nhập lại.
  Future<void> _markExpired() async {
    await _clearSession();
    if (await _autoLogin()) return;
    _expired = true;
    notifyListeners();
  }

  /// Đăng nhập lại bằng mật khẩu đã lưu; `true` nếu xong.
  ///
  /// Thất bại thì **giữ** mật khẩu: Firebase báo mất mạng và sai mật khẩu
  /// giống hệt nhau, xoá nhầm lúc rớt mạng là bắt người dùng gõ lại đúng thứ
  /// tính năng này sinh ra để tránh. Mật khẩu sai thật thì form vẫn điền sẵn,
  /// người dùng sửa và đăng nhập tay thành công là ghi đè.
  Future<bool> _autoLogin() async {
    final creds = await _saved.forAutoLogin(api.source);
    if (creds == null) return false;
    try {
      await login(creds.email, creds.password);
      return true;
    } catch (e) {
      debugPrint('Tự đăng nhập lại thất bại: $e');
      return false;
    }
  }

  void _resetReadingSync() {
    _syncGen++;
    readingSync.value = ReadingSyncState.idle;
  }

  Future<void> _clearSession() async {
    _resetReadingSync();
    api.authToken = null;
    api.refreshToken = null;
    api.userId = null;
    _user = null;
    await prefs.clearSession(api.source);
  }

  @override
  void dispose() {
    readingSync.dispose();
    super.dispose();
  }

  void _setBusy(bool v) {
    _busy = v;
    notifyListeners();
  }
}
