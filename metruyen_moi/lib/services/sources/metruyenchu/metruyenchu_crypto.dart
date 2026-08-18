import 'dart:isolate';

import 'package:encrypt/encrypt.dart';

/// Giải mã nội dung chương của backend `metruyenchu.co`.
///
/// Cơ chế (rút từ `libapp.so` → `utils/secury.dart` + `env.g.dart`):
///   - Chuỗi `content` dạng `"<ciphertextBase64>.<ivBase64>"` — tách theo dấu `.`.
///   - `key` = base64-decode của khoá cố định (envied) = 32 byte (AES-256).
///   - AES-256-CBC + PKCS7, IV = phần sau dấu `.` (16 byte, ngẫu nhiên mỗi request).
///   - Kết quả UTF-8; `\n` phân đoạn văn.
///
/// ⚠️ PHẢI tách dấu `.` TRƯỚC khi base64-decode — decode cả chuỗi sẽ lệch
/// alignment (độ dài ciphertext-b64 không chia hết cho 4).
class MetruyenChuCrypto {
  MetruyenChuCrypto._();

  /// Khoá AES-256 (base64, 32 byte sau khi decode). Nguồn: `Env.encryptKey`.
  static const String _keyBase64 =
      'KEBsZLZ/tAWRnep69QA8rfeCufLtunbeCyDLJ/v2DjY=';

  static final Key _key = Key.fromBase64(_keyBase64);
  static final Encrypter _encrypter = Encrypter(
    AES(_key, mode: AESMode.cbc, padding: 'PKCS7'),
  );

  /// Giải mã [content] (`"<ct>.<iv>"`) -> văn bản thuần.
  static String decrypt(String content) {
    final dot = content.lastIndexOf('.');
    if (dot <= 0 || dot >= content.length - 1) {
      throw const FormatException('Định dạng nội dung không hợp lệ.');
    }
    final cipherB64 = content.substring(0, dot);
    final ivB64 = content.substring(dot + 1);
    return _encrypter.decrypt(
      Encrypted.fromBase64(cipherB64),
      iv: IV.fromBase64(ivB64),
    );
  }

  /// Giải mã rồi tách thành các đoạn văn (bỏ dòng trống).
  static List<String> decryptParagraphs(String content) {
    return decrypt(content)
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  /// Giải mã [decryptParagraphs] trong một isolate để không giật khung hình
  /// khi đọc chương dài (source `metruyenchu` là nguồn mặc định).
  ///
  /// [Isolate.run] spawn isolate mới rồi tắt ngay — chi phí nhỏ, chỉ hợp khi nội
  /// dung đủ lớn; mapper giữ bản đồng bộ cho nhánh rẻ.
  static Future<List<String>> decryptParagraphsAsync(String content) {
    return Isolate.run(() => decryptParagraphs(content));
  }
}
