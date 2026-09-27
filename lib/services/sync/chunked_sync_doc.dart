import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'firestore_doc.dart';

/// Gói đồng bộ **nhiều document**: gói to quá trần một document (~900 KB) thì
/// cắt ra nhiều phần thay vì từ chối đồng bộ — tủ truyện to lên là chuyện
/// thường, không được vì thế mà mất dữ liệu.
///
/// Đi **trong khuôn Rules sẵn có** (docId 32 ký tự, đúng 3 trường `blob`,
/// `updatedAt`, `device`) để khỏi phải publish lại Rules:
///
/// - Vừa một document: `blob` là gói mã hoá y như cũ — máy bản cũ vẫn đọc được.
/// - Quá cỡ: document gốc mang `multi1:<N>:<writeId>:<phần 0>`, phần `i` nằm ở
///   document [partId] với `blob` = `<writeId>:<phần i>`. base64 không có dấu
///   `:` nên không bao giờ nhầm với gói một-document.
///
/// Ghi **các phần trước, document gốc sau cùng**: máy đọc giữa chừng thấy phần
/// mang `writeId` khác gốc (đang có máy ghi dở) thì đọc lại, không ghép lẫn hai
/// lượt ghi thành rác.
class ChunkedSyncDoc {
  ChunkedSyncDoc(this._doc, {this.partBytes = defaultPartBytes})
    : assert(partBytes > 0);

  final FirestoreDoc _doc;

  /// Cỡ tối đa phần dữ liệu mỗi document — chừa chỗ cho phần đầu `multi1:…`.
  final int partBytes;

  static const defaultPartBytes = FirestoreDoc.maxBlobBytes - 128;

  static const _tag = 'multi1:';

  /// Chặn số phần đọc từ mạng — document gốc hỏng không được bắt máy đi GET
  /// cả triệu lần. 200 phần ≈ 180 MB, thừa xa cho một tủ truyện đã nén.
  static const _maxParts = 200;

  static const _tornRetries = 2;
  static const _tornDelay = Duration(seconds: 1);

  /// Id document của phần thứ [index] (từ 1) — dẫn ra từ [docId] (vốn bí mật,
  /// sinh từ mã đồng bộ) nên người ngoài không đoán được, dài đúng 32 ký tự
  /// như Rules đòi.
  static String partId(String docId, int index) => sha256
      .convert(utf8.encode('$docId#part$index'))
      .toString()
      .substring(0, 32);

  /// Đọc cả gói (đã ghép lại). `null` nếu chưa có gì.
  Future<SyncDoc?> get(String docId, {required String idToken}) async {
    for (var attempt = 0; ; attempt++) {
      final head = await _doc.get(docId, idToken: idToken);
      if (head == null || !head.blob.startsWith(_tag)) return head;
      final blob = await _joinParts(docId, head.blob, idToken);
      if (blob != null) {
        return SyncDoc(
          blob: blob,
          updatedAt: head.updatedAt,
          device: head.device,
        );
      }
      if (attempt >= _tornRetries) {
        throw const SyncNetworkException(
          'Máy khác đang ghi dở gói đồng bộ — lát nữa thử lại.',
        );
      }
      await Future<void>.delayed(_tornDelay);
    }
  }

  /// Ghi cả gói, tự cắt nhiều phần khi quá cỡ.
  Future<void> put(
    String docId, {
    required String idToken,
    required String blob,
    required int updatedAt,
    required String device,
  }) async {
    Future<void> write(String id, String b) => _doc.put(
      id,
      idToken: idToken,
      blob: b,
      updatedAt: updatedAt,
      device: device,
    );

    if (blob.length <= partBytes) return write(docId, blob);

    final parts = [
      for (var i = 0; i < blob.length; i += partBytes)
        blob.substring(i, min(i + partBytes, blob.length)),
    ];
    final writeId = _newWriteId();
    await Future.wait([
      for (var i = 1; i < parts.length; i++)
        write(partId(docId, i), '$writeId:${parts[i]}'),
    ]);
    // Gốc sau cùng: tới lúc này mọi phần của lượt ghi đã nằm sẵn trên mạng.
    await write(docId, '$_tag${parts.length}:$writeId:${parts.first}');
    // Phần thừa của lượt trước (khi gói co lại) cứ để đó: Rules không cho xoá,
    // mà gốc đã ghi rõ số phần nên không ai đọc tới chúng.
  }

  /// Ghép các phần theo đầu `multi1:` của gốc. `null` khi thiếu phần hoặc phần
  /// thuộc lượt ghi khác (đang có máy ghi dở) — người gọi đọc lại.
  Future<String?> _joinParts(String docId, String head, String idToken) async {
    final header = head.substring(_tag.length).split(':');
    final n = header.isNotEmpty ? int.tryParse(header[0]) : null;
    if (header.length < 3 || n == null || n < 2 || n > _maxParts) {
      throw const SyncNetworkException('Dữ liệu đồng bộ hỏng (đầu gói lạ).');
    }
    final writeId = header[1];
    final first = header.sublist(2).join(':');
    final rest = await Future.wait([
      for (var i = 1; i < n; i++) _doc.get(partId(docId, i), idToken: idToken),
    ]);
    final buf = StringBuffer(first);
    final prefix = '$writeId:';
    for (final part in rest) {
      if (part == null || !part.blob.startsWith(prefix)) return null;
      buf.write(part.blob.substring(prefix.length));
    }
    return buf.toString();
  }

  static String _newWriteId() {
    final r = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}
