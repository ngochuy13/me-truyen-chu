import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

/// Một phiên Firebase (idToken dùng làm Bearer cho backend metruyenchu).
class FirebaseSession {
  final String idToken;
  final String refreshToken;
  final String localId;

  const FirebaseSession({
    required this.idToken,
    required this.refreshToken,
    required this.localId,
  });
}

/// Lỗi đăng nhập/đăng ký Firebase, đã dịch sang tiếng Việt.
class FirebaseAuthException implements Exception {
  final String message;
  const FirebaseAuthException(this.message);
  @override
  String toString() => message;
}

/// Đăng nhập/đăng ký/làm mới token qua **Firebase Identity Toolkit REST API**
/// (không cần Firebase SDK). App dùng idToken trả về làm `Authorization: Bearer`
/// cho mọi request cần đăng nhập.
class FirebaseAuthRest {
  FirebaseAuthRest({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? AppConfig.firebaseApiKey;

  final http.Client _client;
  final String _apiKey;

  static const _identityBase =
      'https://identitytoolkit.googleapis.com/v1/accounts';
  static const _secureTokenBase = 'https://securetoken.googleapis.com/v1/token';

  Future<FirebaseSession> signIn(String email, String password) =>
      _passwordCall('signInWithPassword', email, password);

  Future<FirebaseSession> signUp(String email, String password) =>
      _passwordCall('signUp', email, password);

  /// Tạo/mở một phiên **ẩn danh** — không email, không mật khẩu.
  ///
  /// Dùng cho đồng bộ nhiều máy: Firestore Rules chỉ cần `request.auth != null`
  /// để chặn người lạ quét bừa, còn "ai là chủ dữ liệu" thì đã do mã đồng bộ
  /// quyết định (xem `SyncCode`). Mỗi máy là một user ẩn danh khác nhau và
  /// **không** cần dùng chung tài khoản.
  ///
  /// Nhớ giữ lại [FirebaseSession.refreshToken]: mất nó là mất luôn user ẩn
  /// danh đó (không có cách đăng nhập lại), tuy với đồng bộ thì cũng chỉ tốn
  /// thêm một user mới chứ không mất dữ liệu.
  Future<FirebaseSession> signInAnonymously() async {
    final uri = Uri.parse('$_identityBase:signUp?key=$_apiKey');
    final body = await _post(uri, {'returnSecureToken': true});
    return FirebaseSession(
      idToken: body['idToken']?.toString() ?? '',
      refreshToken: body['refreshToken']?.toString() ?? '',
      localId: body['localId']?.toString() ?? '',
    );
  }

  Future<FirebaseSession> _passwordCall(
    String action,
    String email,
    String password,
  ) async {
    final uri = Uri.parse('$_identityBase:$action?key=$_apiKey');
    final body = await _post(uri, {
      'email': email.trim(),
      'password': password,
      'returnSecureToken': true,
    });
    return FirebaseSession(
      idToken: body['idToken']?.toString() ?? '',
      refreshToken: body['refreshToken']?.toString() ?? '',
      localId: body['localId']?.toString() ?? '',
    );
  }

  /// Làm mới idToken đã hết hạn (idToken sống ~1 giờ).
  Future<FirebaseSession> refresh(String refreshToken) async {
    final uri = Uri.parse('$_secureTokenBase?key=$_apiKey');
    late final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {'content-type': 'application/x-www-form-urlencoded'},
            body: {
              'grant_type': 'refresh_token',
              'refresh_token': refreshToken,
            },
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const FirebaseAuthException('Không kết nối được máy chủ xác thực.');
    }
    final body = _decode(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw const FirebaseAuthException('Phiên đăng nhập đã hết hạn.');
    }
    return FirebaseSession(
      idToken: body['id_token']?.toString() ?? '',
      refreshToken: body['refresh_token']?.toString() ?? refreshToken,
      localId: body['user_id']?.toString() ?? '',
    );
  }

  Future<Map<String, dynamic>> _post(
    Uri uri,
    Map<String, dynamic> payload,
  ) async {
    late final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {'content-type': 'application/json'},
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const FirebaseAuthException('Không kết nối được máy chủ xác thực.');
    }
    final body = _decode(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw FirebaseAuthException(_mapError(body));
    }
    return body;
  }

  Map<String, dynamic> _decode(http.Response res) {
    try {
      final decoded = json.decode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Dịch mã lỗi Firebase sang thông điệp tiếng Việt.
  String _mapError(Map<String, dynamic> body) {
    final code = body['error'] is Map
        ? (body['error']['message']?.toString() ?? '')
        : '';
    if (code.startsWith('EMAIL_NOT_FOUND') ||
        code.startsWith('INVALID_PASSWORD') ||
        code.startsWith('INVALID_LOGIN_CREDENTIALS')) {
      return 'Email hoặc mật khẩu không đúng.';
    }
    if (code.startsWith('EMAIL_EXISTS')) return 'Email này đã được đăng ký.';
    if (code.startsWith('INVALID_EMAIL')) return 'Email không hợp lệ.';
    if (code.startsWith('WEAK_PASSWORD')) {
      return 'Mật khẩu quá yếu (tối thiểu 6 ký tự).';
    }
    if (code.startsWith('USER_DISABLED')) return 'Tài khoản đã bị khoá.';
    if (code.startsWith('ADMIN_ONLY_OPERATION')) {
      // Chỉ gặp khi đăng nhập ẩn danh mà chưa bật Anonymous trong Console.
      return 'Project Firebase chưa bật đăng nhập ẩn danh '
          '(Authentication -> Sign-in method -> Anonymous).';
    }
    if (code.startsWith('OPERATION_NOT_ALLOWED')) {
      return 'Cách đăng nhập này chưa được bật trong project Firebase.';
    }
    if (code.startsWith('TOO_MANY_ATTEMPTS')) {
      return 'Thử quá nhiều lần, vui lòng thử lại sau ít phút.';
    }
    return 'Xác thực thất bại. Vui lòng thử lại.';
  }

  void dispose() => _client.close();
}
