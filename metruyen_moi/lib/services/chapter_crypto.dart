import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';

/// Giải mã nội dung chương của metruyencv.
///
/// Cơ chế (rút ra từ frontend của họ): client tự sinh một chuỗi [hash]
/// 16 ký tự và gửi kèm khi lấy chương; server mã hoá nội dung bằng chính
/// hash đó rồi trả về base64. Khoá giải mã suy ra từ hash:
///
///   key = SHA1( base64(hash + hash)[:16] ).hexdigest[:16]
///   AES-128-CBC, key = iv = key (dạng UTF-8), padding PKCS7
class ChapterCrypto {
  /// Sinh hash ngẫu nhiên 16 ký tự hex. [seed] để kết quả ổn định khi test.
  static String randomHash(int seed) {
    const chars = '0123456789abcdef';
    final buf = StringBuffer();
    var x = seed & 0x7fffffff;
    for (var i = 0; i < 16; i++) {
      // LCG đơn giản, đủ ngẫu nhiên cho mục đích tạo hash.
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      buf.write(chars[(x >> 8) % 16]);
    }
    return buf.toString();
  }

  /// Suy ra khoá 16 ký tự từ [hash].
  static String _deriveKey(String hash) {
    final keySeed = base64.encode(utf8.encode(hash + hash)).substring(0, 16);
    final digest = sha1.convert(utf8.encode(keySeed)).toString();
    return digest.substring(0, 16);
  }

  /// Giải mã [content] (base64) đã lấy bằng [hash]. Trả về văn bản thuần.
  static String decrypt(String content, String hash) {
    final k = _deriveKey(hash);
    final key = Key.fromUtf8(k);
    final iv = IV.fromUtf8(k);
    final encrypter =
        Encrypter(AES(key, mode: AESMode.cbc, padding: 'PKCS7'));
    return encrypter.decrypt(Encrypted.fromBase64(content), iv: iv);
  }
}
