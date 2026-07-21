import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';

/// Giải mã nội dung chương của backend lonoapp/metruyencv.
///
/// Cơ chế (rút từ frontend metruyencv): client tự sinh [hash] 16 ký tự và gửi
/// kèm; server mã hoá bằng chính hash đó rồi trả base64. Khoá suy ra từ hash:
///
///   key = SHA1( base64(hash + hash)[:16] ).hexdigest[:16]   // 16 ký tự ASCII
///   iv  = key                                                // iv == key
///   AES-128-CBC, padding PKCS7
///
/// Một số nội dung (vd novel tiếng Anh miễn phí) trả **plaintext** — khi giải mã
/// thất bại ta coi như văn bản thuần.
class LonoCrypto {
  LonoCrypto._();

  /// Sinh hash ngẫu nhiên 16 ký tự hex. [seed] để kết quả ổn định khi test.
  static String randomHash(int seed) {
    const chars = '0123456789abcdef';
    final buf = StringBuffer();
    var x = seed & 0x7fffffff;
    for (var i = 0; i < 16; i++) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      buf.write(chars[(x >> 8) % 16]);
    }
    return buf.toString();
  }

  static String _deriveKey(String hash) {
    final keySeed = base64.encode(utf8.encode(hash + hash)).substring(0, 16);
    return sha1.convert(utf8.encode(keySeed)).toString().substring(0, 16);
  }

  /// Giải mã [content] lấy bằng [hash]. Nếu không phải ciphertext hợp lệ thì
  /// trả về chính [content] (đã là văn bản thuần).
  static String decrypt(String content, String hash) {
    try {
      final k = _deriveKey(hash);
      final key = Key.fromUtf8(k);
      final iv = IV.fromUtf8(k);
      final encrypter = Encrypter(AES(key, mode: AESMode.cbc, padding: 'PKCS7'));
      return encrypter.decrypt(Encrypted.fromBase64(content), iv: iv);
    } catch (_) {
      return content; // nội dung đã là plaintext
    }
  }

  /// Giải mã rồi tách thành các đoạn văn (bỏ dòng trống).
  static List<String> decryptParagraphs(String content, String hash) {
    return decrypt(content, hash)
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}
