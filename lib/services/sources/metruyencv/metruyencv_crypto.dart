import 'dart:convert';

import 'package:encrypt/encrypt.dart';

import '../../api_types.dart';

/// Giải mã nội dung chương của backend `worker.metruyencv.com`.
///
/// Server có hai chế độ trả `content`:
///
/// 1. **Có `?hash=`** — AES-128 theo hash client tự sinh. Giải được, nhưng
///    server **xáo trộn thứ tự đoạn văn** (chống cào dữ liệu) và bỏ tiêu đề →
///    đọc không ra nghĩa. Không dùng.
/// 2. **Không `hash`** — trả "phong bì" Laravel `{iv, value, mac, tag}` đã
///    base64, thứ tự đoạn văn **đúng nguyên bản**. Đây là đường app chính chủ
///    đi (rút từ `libapp.so` 1.4.4 → `APIClient.getChapterDetailsEncrypt`).
///
/// Chi tiết chế độ 2 — server chèn [_keyLength] ký tự rác vào giữa chuỗi
/// base64 tại vị trí [_keyOffset], và **chính đoạn rác đó là khoá AES-128**:
///
/// ```dart
/// final key   = content.substring(17, 33);        // 16 ký tự = khoá
/// final clean = content.replaceAll(key, '');      // gỡ rác khỏi base64
/// final env   = jsonDecode(utf8.decode(base64.decode(base64.normalize(clean))));
/// final text  = AES128-CBC/PKCS7(env['value'], key: key, iv: env['iv']);
/// ```
class MetruyenCvCrypto {
  MetruyenCvCrypto._();

  /// Vị trí đoạn rác (cũng là khoá) được chèn vào chuỗi base64.
  static const int _keyOffset = 17;

  /// Độ dài đoạn rác — đúng bằng độ dài khoá AES-128.
  static const int _keyLength = 16;

  /// Giải mã phong bì [content] -> văn bản thuần (đã đúng thứ tự).
  static String decrypt(String content) {
    if (content.length <= _keyOffset + _keyLength) {
      throw const ApiException('Nội dung chương không hợp lệ.');
    }
    final key = content.substring(_keyOffset, _keyOffset + _keyLength);
    final envelope = _decodeEnvelope(content.replaceAll(key, ''));
    final iv = envelope['iv']?.toString();
    final value = envelope['value']?.toString();
    if (iv == null || value == null) {
      throw const ApiException('Nội dung chương thiếu dữ liệu giải mã.');
    }
    final encrypter = Encrypter(
      AES(Key.fromUtf8(key), mode: AESMode.cbc, padding: 'PKCS7'),
    );
    return encrypter.decrypt(
      Encrypted.fromBase64(value),
      iv: IV.fromBase64(iv),
    );
  }

  static Map<String, dynamic> _decodeEnvelope(String clean) {
    try {
      final bytes = base64.decode(base64.normalize(clean));
      return json.decode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiException('Không đọc được nội dung chương.');
    }
  }

  /// Giải mã rồi tách thành các đoạn văn (bỏ dòng trống).
  ///
  /// Dòng đầu luôn lặp lại tiêu đề chương — bỏ đi vì màn đọc đã hiển thị tiêu
  /// đề riêng. Truyền [title] để so khớp.
  static List<String> decryptParagraphs(String content, {String? title}) {
    final paragraphs = decrypt(
      content,
    ).split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final head = title?.trim();
    if (head != null &&
        head.isNotEmpty &&
        paragraphs.isNotEmpty &&
        paragraphs.first == head) {
      paragraphs.removeAt(0);
    }
    return List.unmodifiable(paragraphs);
  }
}
