import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encrypt/encrypt.dart';

/// Mã hoá đầu-cuối cho gói dữ liệu đồng bộ.
///
/// Firestore là kho của Google, không phải của mình: quản trị viên project,
/// bất cứ ai lỡ cầm được service account, và cả bản backup của Google đều thấy
/// nội dung document. Nên cái bay lên mạng phải là **base64 vô nghĩa** — khoá
/// giải chỉ nằm trong mã đồng bộ, mà mã đồng bộ thì không bao giờ rời máy.
///
/// Dùng **AES-256-GCM**, không phải CBC: GCM có sẵn thẻ xác thực, nên sửa một
/// byte trong ciphertext là [open] ném lỗi chứ không trả ra rác rồi để tầng
/// trên trộn rác đó vào tủ truyện.
///
/// Khuôn dữ liệu: `base64( iv[12] ++ ciphertext ++ tag[16] )`. IV nằm ngay đầu
/// vì bên giải cần nó trước khi giải được gì; IV **không** phải bí mật, chỉ
/// phải **không lặp** — nên mỗi lần [seal] lại bốc một IV mới toanh.
///
/// Bản rõ được **nén gzip trước khi mã hoá** (mã hoá xong thì hết nén được):
/// tủ truyện cả nghìn bộ lặp tên trường liên tục, không nén là vượt trần
/// ~1 MB của Firestore và cả tài khoản ngừng đồng bộ. [open] vẫn đọc được gói
/// cũ chưa nén — nhận ra nhờ hai byte đầu của gzip.
class SyncCrypto {
  SyncCrypto._();

  /// Độ dài IV chuẩn của GCM (96 bit) — dùng đúng con số này thì không phải
  /// băm lại IV, nhanh và đúng chuẩn.
  static const ivLength = 12;

  /// Mã hoá [plain] bằng [key] (32 byte) -> chuỗi base64 để nhét vào Firestore.
  static String seal(String plain, Uint8List key) {
    _checkKey(key);
    final iv = IV.fromSecureRandom(ivLength);
    final encrypter = Encrypter(AES(Key(key), mode: AESMode.gcm));
    final sealed = encrypter.encryptBytes(
      const GZipEncoder().encodeBytes(utf8.encode(plain)),
      iv: iv,
    );
    return base64.encode(<int>[...iv.bytes, ...sealed.bytes]);
  }

  /// Giải [blob] về chuỗi gốc. Ném [SyncCryptoException] nếu sai khoá, sai
  /// khuôn, hoặc nội dung đã bị sửa.
  static String open(String blob, Uint8List key) {
    _checkKey(key);
    final Uint8List raw;
    try {
      raw = base64.decode(blob);
    } on FormatException {
      throw const SyncCryptoException(
        'Dữ liệu đồng bộ hỏng (không phải base64).',
      );
    }
    if (raw.length <= ivLength) {
      throw const SyncCryptoException('Dữ liệu đồng bộ hỏng (quá ngắn).');
    }
    final iv = IV(Uint8List.sublistView(raw, 0, ivLength));
    final body = Encrypted(Uint8List.sublistView(raw, ivLength));
    final encrypter = Encrypter(AES(Key(key), mode: AESMode.gcm));
    final List<int> bytes;
    try {
      bytes = encrypter.decryptBytes(body, iv: iv);
    } catch (_) {
      // GCM ném khi thẻ xác thực không khớp — gần như luôn là *sai mã đồng bộ*,
      // nên nói thẳng cái đó thay vì đổ tại "lỗi giải mã".
      throw const SyncCryptoException(
        'Không giải mã được dữ liệu — nhiều khả năng mã đồng bộ không khớp.',
      );
    }
    return utf8.decode(
      _isGzip(bytes) ? GZipDecoder().decodeBytes(bytes) : bytes,
    );
  }

  /// Gói cũ là JSON trần (mở đầu bằng `{`), không bao giờ trùng magic gzip.
  static bool _isGzip(List<int> b) =>
      b.length > 2 && b[0] == 0x1f && b[1] == 0x8b;

  static void _checkKey(Uint8List key) {
    if (key.length != 32) {
      throw SyncCryptoException('Khoá phải dài 32 byte (đang ${key.length}).');
    }
  }
}

/// Không mã hoá/giải mã được — [message] đã là tiếng Việt cho người dùng.
class SyncCryptoException implements Exception {
  final String message;
  const SyncCryptoException(this.message);
  @override
  String toString() => message;
}
