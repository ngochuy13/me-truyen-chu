import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:isolate';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import '../api_types.dart';
import '../novel_backend.dart';
import 'hedged_request.dart';

/// Đầu gọi HTTP dùng chung cho mọi nguồn: dựng URL, gắn header, timeout, log,
/// **tự nhảy sang tên miền dự phòng khi một tên miền chết**, GET treo thì bắn
/// thêm lượt song song ([hedged]), thử lại một lần khi 401, và quy lỗi mạng về
/// [ApiException] tiếng Việt.
///
/// Nguồn mới chỉ khai [baseUrls] / [logName] / [httpClient], viết [headers] và
/// [unwrap] cho đúng envelope của mình — không chép lại try/catch/timeout nữa.
///
/// ```dart
/// class AbcBackend extends NovelBackend with SourceHttp { ... }
/// ```
mixin SourceHttp on NovelBackend {
  /// Timeout mặc định cho mọi request. Nguồn nào chậm (clone truyenfull,
  /// WordPress nặng) có thể ghi đè [timeout] lên giá trị riêng của mình.
  static const Duration _defaultTimeout = Duration(seconds: 20);

  /// Thời gian chờ tối đa cho mỗi request. **Mỗi nguồn tự quyết định** —
  /// ghi đè getter này nếu host của nguồn hay chậm hơn mức chung. Không đặt
  /// quá dài (trên 20s) vì người dùng cảm nhận như app treo, đặt quá ngắn thì
  /// nguồn legit chậm bị đánh rơi.
  Duration get timeout => _defaultTimeout;

  /// Host chính + các host dự phòng **của cùng một backend** (khác tên miền,
  /// chung dữ liệu và chung bộ endpoint). Phần tử đầu là host mặc định.
  ///
  /// Nguồn chỉ có một tên miền thì khai đúng một phần tử — [_sendOverHosts] tự
  /// rút về hành vi cũ, không tốn thêm request nào.
  ///
  /// ⚠️ Chỉ xếp vào đây host đã kiểm chứng là **cùng dữ liệu**. Host lạ nằm
  /// trong danh sách nghĩa là app có thể âm thầm đọc kho khác.
  List<String> get baseUrls;

  /// Vị trí host đang dùng trong [baseUrls].
  int _hostIndex = 0;

  /// Host đang dùng. Đổi khi [_sendOverHosts] nhảy host.
  String get baseUrl => baseUrls[_hostIndex];

  /// Nhãn hiện trong log lúc debug.
  String get logName;

  http.Client get httpClient;

  /// Header cho mỗi request. [json] = có body JSON, [auth] = cần token.
  Map<String, String> headers({required bool auth, required bool json});

  /// Bóc envelope của nguồn -> phần dữ liệu, hoặc ném [ApiException].
  Future<dynamic> unwrap(http.Response res);

  Future<dynamic> get(
    String path,
    Map<String, dynamic> query, {
    bool auth = false,
  }) => _send('GET', path, query, auth: auth);

  Future<dynamic> post(
    String path,
    Map<String, dynamic> payload, {
    bool auth = false,
  }) => _send('POST', path, const {}, auth: auth, body: payload);

  Uri _uri(String base, String path, Map<String, dynamic> query) =>
      Uri.parse('$base/$path').replace(
        queryParameters: query.isEmpty
            ? null
            : query.map((k, v) => MapEntry(k, v.toString())),
      );

  Future<dynamic> _send(
    String method,
    String path,
    Map<String, dynamic> query, {
    required bool auth,
    Map<String, dynamic>? body,
    bool retried = false,
  }) async {
    final res = await _sendOverHosts(
      method,
      path,
      query,
      auth: auth,
      body: body,
    );
    if (auth &&
        res.statusCode == 401 &&
        !retried &&
        await refreshExpiredToken()) {
      return _send(method, path, query, auth: auth, body: body, retried: true);
    }
    return await unwrap(res);
  }

  /// Gửi request, **lỗi kết nối thì thử host dự phòng kế tiếp**. Host nào trả
  /// lời được sẽ thành host mặc định cho các request sau (khỏi phải chờ hết
  /// timeout của host chết mỗi lần gọi).
  ///
  /// Chỉ nhảy host với `GET`: gọi lại `GET` là vô hại, còn `POST` có thể đã tới
  /// máy chủ trước khi timeout — gửi lại sang host khác (cùng CSDL) là nguy cơ
  /// ghi trùng. `POST` vẫn đi đúng host đang chọn, nên một `GET` thành công
  /// trước đó đã kịp đưa nó sang host sống.
  ///
  /// Có response — kể cả `4xx`/`5xx` — nghĩa là host còn sống: trả thẳng cho
  /// [unwrap] xử lý, không nhảy host.
  Future<http.Response> _sendOverHosts(
    String method,
    String path,
    Map<String, dynamic> query, {
    required bool auth,
    Map<String, dynamic>? body,
  }) async {
    final hosts = baseUrls;
    final attempts = method == 'GET' ? hosts.length : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      final index = (_hostIndex + attempt) % hosts.length;
      final uri = _uri(hosts[index], path, query);
      try {
        final h = headers(auth: auth, json: body != null);
        // GET treo (bị chặn lúc bắt tay TLS) thì bắn thêm lượt — xem [hedged].
        final res =
            await (method == 'GET'
                    ? hedged(() => httpClient.get(uri, headers: h))
                    : httpClient.post(uri, headers: h, body: json.encode(body)))
                .timeout(timeout);
        _log(method, uri, status: res.statusCode);
        // Có response (kể cả 4xx/5xx) là host còn sống -> nguồn khoẻ.
        healthy.value = true;
        if (index != _hostIndex) {
          _hostIndex = index;
          _logHostSwitch(hosts[index]);
        }
        return res;
      } catch (e) {
        _log(method, uri, error: e);
      }
    }
    // Thử hết host mà vẫn không về được response -> nguồn đang lỗi. UI đọc
    // cờ này để hiện cảnh báo, không để người dùng tự đoán.
    healthy.value = false;
    throw const ApiException('Không kết nối được máy chủ. Kiểm tra mạng.');
  }

  /// Body đã decode UTF-8 (giữ dấu tiếng Việt), `null` nếu không phải JSON.
  ///
  /// JSON của feed/danh sách (vài chục KB trở lên) decode xong gom string toàn
  /// bộ — chạy trong isolate riêng để không nghẽn frame UI ở payload lớn, giống
  /// precedent `FeedCache` / epub. Body nhỏ thì decode ngay tại đây (spawn
  /// isolate cho JSON bé là phí tổn hơn lợi).
  static const int _isolateDecodeThreshold = 16 * 1024; // byte

  Future<dynamic> decodeBody(http.Response res) async {
    try {
      final bytes = res.bodyBytes;
      if (bytes.length < _isolateDecodeThreshold) {
        return json.decode(utf8.decode(bytes));
      }
      // Chỉ Uint8List (serializable) qua biên giới isolate, không kéo http.Response.
      return await Isolate.run(() => json.decode(utf8.decode(bytes)));
    } catch (_) {
      return null;
    }
  }

  void _log(String method, Uri uri, {int? status, Object? error}) {
    if (!kDebugMode) return;
    final result = error != null ? 'ERR $error' : 'HTTP $status';
    developer.log('$method $uri  ->  $result', name: logName);
  }

  void _logHostSwitch(String host) {
    if (!kDebugMode) return;
    developer.log('Chuyển sang host dự phòng: $host', name: logName);
  }
}
