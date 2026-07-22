import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import '../api_types.dart';
import '../novel_backend.dart';

/// Đầu gọi HTTP dùng chung cho mọi nguồn: dựng URL, gắn header, timeout, log,
/// thử lại một lần khi 401, và quy lỗi mạng về [ApiException] tiếng Việt.
///
/// Nguồn mới chỉ khai [baseUrl] / [logName] / [httpClient], viết [headers] và
/// [unwrap] cho đúng envelope của mình — không chép lại try/catch/timeout nữa.
///
/// ```dart
/// class AbcBackend extends NovelBackend with SourceHttp { ... }
/// ```
mixin SourceHttp on NovelBackend {
  static const Duration _timeout = Duration(seconds: 20);

  String get baseUrl;

  /// Nhãn hiện trong log lúc debug.
  String get logName;

  http.Client get httpClient;

  /// Header cho mỗi request. [json] = có body JSON, [auth] = cần token.
  Map<String, String> headers({required bool auth, required bool json});

  /// Bóc envelope của nguồn -> phần dữ liệu, hoặc ném [ApiException].
  dynamic unwrap(http.Response res);

  /// Cho nguồn cơ hội làm mới token rồi thử lại **một lần** khi gặp 401.
  Future<bool> refreshExpiredToken() async => false;

  Future<dynamic> get(
    String path,
    Map<String, dynamic> query, {
    bool auth = false,
  }) => _send('GET', _uri(path, query), auth: auth);

  Future<dynamic> post(
    String path,
    Map<String, dynamic> payload, {
    bool auth = false,
  }) => _send('POST', _uri(path, const {}), auth: auth, body: payload);

  Uri _uri(String path, Map<String, dynamic> query) =>
      Uri.parse('$baseUrl/$path').replace(
        queryParameters: query.isEmpty
            ? null
            : query.map((k, v) => MapEntry(k, v.toString())),
      );

  Future<dynamic> _send(
    String method,
    Uri uri, {
    required bool auth,
    Map<String, dynamic>? body,
    bool retried = false,
  }) async {
    final http.Response res;
    try {
      final h = headers(auth: auth, json: body != null);
      res =
          await (method == 'GET'
                  ? httpClient.get(uri, headers: h)
                  : httpClient.post(uri, headers: h, body: json.encode(body)))
              .timeout(_timeout);
    } catch (e) {
      _log(method, uri, error: e);
      throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
    }
    _log(method, uri, status: res.statusCode);
    if (auth &&
        res.statusCode == 401 &&
        !retried &&
        await refreshExpiredToken()) {
      return _send(method, uri, auth: auth, body: body, retried: true);
    }
    return unwrap(res);
  }

  /// Body đã decode UTF-8 (giữ dấu tiếng Việt), `null` nếu không phải JSON.
  dynamic decodeBody(http.Response res) {
    try {
      return json.decode(utf8.decode(res.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  void _log(String method, Uri uri, {int? status, Object? error}) {
    if (!kDebugMode) return;
    final result = error != null ? 'ERR $error' : 'HTTP $status';
    developer.log('$method $uri  ->  $result', name: logName);
  }
}
