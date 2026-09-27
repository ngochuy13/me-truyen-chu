import 'dart:convert';

import 'package:encrypt/encrypt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/firebase_auth_rest.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_progress.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sync/chunked_sync_doc.dart';
import 'package:metruyen_moi/services/sync/firestore_doc.dart';
import 'package:metruyen_moi/services/sync/sync_code.dart';
import 'package:metruyen_moi/services/sync/sync_crypto.dart';
import 'package:metruyen_moi/services/sync/sync_service.dart';

Story _book(String id, {String name = 'Truyện', int chapters = 100}) => Story(
  id: id,
  name: name,
  slug: '',
  synopsis: '',
  author: 'Ai đó',
  statusName: 'Đang ra',
  latestIndex: chapters,
  chapterCount: chapters,
  poster: const Poster(url: 'https://x/cover.jpg'),
);

const _layout = 'noto-serif|19.0|1.75|390.0';

/// Firestore + Identity Toolkit giả, đủ đúng khuôn REST để test bắt được lỗi
/// sai định dạng chứ không chỉ sai logic.
class _FakeCloud {
  /// docId -> các trường đã gỡ nhãn kiểu.
  final Map<String, Map<String, dynamic>> docs = {};

  /// Body thô của mọi lần PATCH — dùng để soi xem cái bay lên mạng có bị lộ
  /// chữ nào không.
  final List<String> writtenBodies = [];

  int anonymousSignUps = 0;
  int refreshes = 0;
  int reads = 0;

  /// Bấy nhiêu lần gọi Firestore kế tiếp sẽ trả 401 (giả cảnh token hết hạn).
  int expireNext = 0;

  http.Client get client => MockClient(_handle);

  Future<http.Response> _handle(http.Request req) async {
    final url = req.url.toString();
    if (url.contains('identitytoolkit') && url.contains(':signUp')) {
      anonymousSignUps++;
      return _json({
        'idToken': 'id-$anonymousSignUps',
        'refreshToken': 'refresh-$anonymousSignUps',
        'localId': 'anon-$anonymousSignUps',
      });
    }
    if (url.contains('securetoken')) {
      refreshes++;
      return _json({
        'id_token': 'id-refreshed-$refreshes',
        'refresh_token': 'refresh-kept',
        'user_id': 'anon-1',
      });
    }
    if (url.contains('firestore')) {
      if (req.headers['authorization']?.startsWith('Bearer ') != true) {
        return _json({
          'error': {'message': 'MISSING_TOKEN'},
        }, 403);
      }
      if (expireNext > 0) {
        expireNext--;
        return _json({
          'error': {'message': 'EXPIRED'},
        }, 401);
      }
      final docId = req.url.pathSegments.last;
      if (req.method == 'GET') {
        reads++;
        final doc = docs[docId];
        if (doc == null) {
          return _json({
            'error': {'message': 'NOT_FOUND'},
          }, 404);
        }
        return _json({
          'name': 'projects/test/documents/sync/$docId',
          'fields': {
            'blob': {'stringValue': doc['blob']},
            'updatedAt': {'integerValue': doc['updatedAt'].toString()},
            'device': {'stringValue': doc['device']},
          },
        });
      }
      if (req.method == 'PATCH') {
        writtenBodies.add(req.body);
        final fields =
            (jsonDecode(req.body) as Map)['fields'] as Map<String, dynamic>;
        docs[docId] = {
          'blob': fields['blob']['stringValue'],
          'updatedAt': int.parse(fields['updatedAt']['integerValue'] as String),
          'device': fields['device']['stringValue'],
        };
        return _json({'name': 'projects/test/documents/sync/$docId'});
      }
    }
    return _json({
      'error': {'message': 'UNEXPECTED ${req.method} $url'},
    }, 500);
  }

  int get writes => writtenBodies.length;

  static http.Response _json(Map<String, dynamic> body, [int code = 200]) =>
      http.Response(
        jsonEncode(body),
        code,
        headers: {'content-type': 'application/json'},
      );
}

/// Một "máy" — SharedPreferences là biến toàn cục trong test nên hai máy không
/// sống song song được; [activate] nạp lại kho của máy đó, [park] chụp lại.
class _Device {
  _Device(this.label);
  final String label;
  Map<String, Object> _data = {};
  late SharedPreferences sp;
  late Prefs prefs;
}

late _FakeCloud _cloud;

Future<Prefs> _activate(
  _Device d, {
  int partBytes = ChunkedSyncDoc.defaultPartBytes,
}) async {
  SharedPreferences.setMockInitialValues(d._data);
  d.sp = await SharedPreferences.getInstance();
  d.prefs = await Prefs.load();
  SyncService.instance.configure(
    prefs: d.prefs,
    auth: FirebaseAuthRest(client: _cloud.client, apiKey: 'test-key'),
    firestore: FirestoreDoc(client: _cloud.client, projectId: 'test-project'),
    partBytes: partBytes,
  );
  return d.prefs;
}

void _park(_Device d) {
  d._data = {for (final k in d.sp.getKeys()) k: d.sp.get(k)!};
}

void main() {
  setUp(() {
    _cloud = _FakeCloud();
    SyncService.instance.resetForTest();
  });

  group('SyncCode', () {
    test('sinh mã 20 ký tự toàn nằm trong bảng chữ', () {
      for (var i = 0; i < 50; i++) {
        final code = SyncCode.generate();
        expect(code.normalized, hasLength(SyncCode.length));
        for (final ch in code.normalized.split('')) {
          expect(SyncCode.alphabet, contains(ch));
        }
      }
    });

    test('sinh hai lần không trùng nhau', () {
      final codes = {
        for (var i = 0; i < 200; i++) SyncCode.generate().normalized,
      };
      expect(codes, hasLength(200));
    });

    test('gõ thường, có gạch, lẫn O/I/L đều ra cùng một mã', () {
      final canonical = SyncCode.parse('0123456789ABCDEFGHJK');
      expect(
        SyncCode.parse('0123-4567-89ab-cdef-ghjk'),
        canonical,
        reason: 'gạch nối và chữ thường chỉ để nhìn',
      );
      expect(
        SyncCode.parse('o123 4567 89AB CDEF GHJK').normalized,
        canonical.normalized,
        reason: 'O đọc thành 0 theo Crockford',
      );
      expect(
        SyncCode.parse('0i23456789ABCDEFGHJK').normalized,
        '0123456789ABCDEFGHJK',
        reason: 'I đọc thành 1',
      );
      expect(
        SyncCode.parse('0L23456789ABCDEFGHJK').normalized,
        '0123456789ABCDEFGHJK',
        reason: 'L đọc thành 1',
      );
    });

    test('từ chối mã sai độ dài hoặc có ký tự lạ', () {
      expect(() => SyncCode.parse('ABC'), throwsA(isA<SyncCodeException>()));
      expect(
        () => SyncCode.parse('0123456789ABCDEFGHJKMN'),
        throwsA(isA<SyncCodeException>()),
      );
      // U bị loại khỏi Crockford và không có luật sửa hộ -> phải báo lỗi.
      expect(
        () => SyncCode.parse('U123456789ABCDEFGHJK'),
        throwsA(isA<SyncCodeException>()),
      );
      expect(SyncCode.tryParse('ABC'), isNull);
    });

    test('docId là 32 hex và không lộ khoá', () {
      final code = SyncCode.generate();
      expect(code.docId, hasLength(32));
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(code.docId), isTrue);
      expect(code.keyBytes, hasLength(32));
      // Hai lần băm khác vùng -> biết docId vẫn không suy ra được khoá.
      final keyHex = code.keyBytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      expect(keyHex, isNot(contains(code.docId)));
      expect(code.docId, isNot(contains(keyHex.substring(0, 32))));
    });

    test('mã khác nhau -> document khác nhau', () {
      final a = SyncCode.parse('0123456789ABCDEFGHJK');
      final b = SyncCode.parse('0123456789ABCDEFGHJM');
      expect(a.docId, isNot(b.docId));
      expect(a.keyBytes, isNot(b.keyBytes));
    });

    test('pretty chia nhóm 4 cho dễ đọc qua điện thoại', () {
      expect(
        SyncCode.parse('0123456789ABCDEFGHJK').pretty,
        '0123-4567-89AB-CDEF-GHJK',
      );
    });
  });

  group('SyncCrypto', () {
    final key = SyncCode.generate().keyBytes;

    test('mã hoá rồi giải ra đúng chuỗi gốc (kể cả tiếng Việt có dấu)', () {
      const plain = '{"truyện":"Kiếm Đế 剑帝","chương":42}';
      expect(SyncCrypto.open(SyncCrypto.seal(plain, key), key), plain);
    });

    test('vẫn mở được gói kiểu cũ (JSON chưa nén)', () {
      const plain = '{"readings":[]}';
      final iv = IV.fromSecureRandom(SyncCrypto.ivLength);
      final sealed = Encrypter(
        AES(Key(key), mode: AESMode.gcm),
      ).encryptBytes(utf8.encode(plain), iv: iv);
      final legacy = base64.encode([...iv.bytes, ...sealed.bytes]);
      expect(SyncCrypto.open(legacy, key), plain);
    });

    test('tủ 1500 bộ vẫn lọt trần Firestore nhờ nén', () {
      final payload = jsonEncode({
        'readings': [
          for (var i = 0; i < 1500; i++)
            {
              'source': 'lono',
              'bookId': '$i',
              'chapterId': '${900000 + i}',
              'chapterIndex': i % 700,
              'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
              'seenLatest': 700,
              'book': {
                'id': '$i',
                'name': 'Ta Tại Tu Hành Thế Giới Làm Cổ Thần $i',
                'slug': 'ta-tai-tu-hanh-the-gioi-lam-co-than-$i',
                'author': 'Tác Giả $i',
                'status': 'Đang ra',
                'latest': 700 + i,
                'cover':
                    'https://static.cdnno.com/poster/ta-tai-tu-hanh-$i/300.jpg',
                'views': 123456 + i,
                'rate': 4.5,
              },
            },
        ],
      });
      final blob = SyncCrypto.seal(payload, key);
      expect(blob.length, lessThan(FirestoreDoc.maxBlobBytes));
      expect(SyncCrypto.open(blob, key), payload);
    });

    test('mỗi lần mã hoá ra một chuỗi khác — IV mới mỗi lượt', () {
      const plain = 'cùng một nội dung';
      expect(SyncCrypto.seal(plain, key), isNot(SyncCrypto.seal(plain, key)));
    });

    test('sai khoá thì không mở được', () {
      final sealed = SyncCrypto.seal('bí mật', key);
      expect(
        () => SyncCrypto.open(sealed, SyncCode.generate().keyBytes),
        throwsA(isA<SyncCryptoException>()),
      );
    });

    test('sửa một byte trong gói là bị phát hiện, không trả ra rác', () {
      final sealed = SyncCrypto.seal('bí mật', key);
      final bytes = base64.decode(sealed);
      bytes[bytes.length - 1] ^= 0xFF; // đụng vào thẻ xác thực GCM
      expect(
        () => SyncCrypto.open(base64.encode(bytes), key),
        throwsA(isA<SyncCryptoException>()),
      );
    });

    test('gói quá ngắn hoặc không phải base64 -> báo lỗi rõ ràng', () {
      expect(
        () => SyncCrypto.open('###', key),
        throwsA(isA<SyncCryptoException>()),
      );
      expect(
        () => SyncCrypto.open(base64.encode([1, 2, 3]), key),
        throwsA(isA<SyncCryptoException>()),
      );
    });
  });

  group('đồng bộ hai máy', () {
    late SyncCode code;
    late _Device a;
    late _Device b;

    setUp(() {
      code = SyncCode.generate();
      a = _Device('A');
      b = _Device('B');
    });

    test(
      'tủ quá trần một document -> cắt nhiều gói, máy B kéo về đủ',
      () async {
        // Trần thật ~900 KB; hạ xuống 2 KB để 300 truyện đã tràn nhiều gói.
        const partBytes = 2000;
        final prefsA = await _activate(a, partBytes: partBytes);
        await prefsA.localReadings.merge(kMetruyenChuSource, [
          for (var i = 0; i < 300; i++)
            Reading(
              bookId: 'b$i',
              chapterId: 'c${i * 7919 % 1000}',
              chapterIndex: i * 37 % 500,
              updatedAt: DateTime(2026, 1, 1).add(Duration(minutes: i * 13)),
              book: _book('b$i', name: 'Truyện ${i * 104729}', chapters: 500),
            ),
        ]);
        expect((await SyncService.instance.enableWith(code)).pushed, isTrue);

        expect(_cloud.docs.length, greaterThan(1), reason: 'phải chia gói');
        expect(
          _cloud.docs[code.docId]!['blob'] as String,
          startsWith('multi1:'),
        );
        for (final doc in _cloud.docs.values) {
          expect((doc['blob'] as String).length, lessThan(partBytes + 128));
        }
        _park(a);

        final prefsB = await _activate(b, partBytes: partBytes);
        final pullB = await SyncService.instance.enableWith(code);
        expect(pullB.pulled.readings, 300);
        expect(prefsB.localReadings.all(), hasLength(300));
      },
    );

    group('ChunkedSyncDoc', () {
      const docId = '0123456789abcdef0123456789abcdef';
      final blob = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' * 3;
      late ChunkedSyncDoc doc;

      setUp(() async {
        doc = ChunkedSyncDoc(
          FirestoreDoc(client: _cloud.client, projectId: 'p'),
          partBytes: 10,
        );
        await doc.put(
          docId,
          idToken: 'tok',
          blob: blob,
          updatedAt: 1,
          device: 'A',
        );
      });

      test(
        'ghi rồi đọc lại đúng từng ký tự, id phần dài 32 như Rules đòi',
        () async {
          expect(_cloud.docs, hasLength(8)); // 78 ký tự / 10 = 8 phần
          for (final id in _cloud.docs.keys) {
            expect(id, hasLength(32));
          }
          expect((await doc.get(docId, idToken: 'tok'))!.blob, blob);
        },
      );

      test(
        'một phần thuộc lượt ghi khác (máy kia ghi dở) -> báo lỗi, không ghép rác',
        () async {
          _cloud.docs[ChunkedSyncDoc.partId(docId, 3)]!['blob'] =
              'khac:XXXXXXXXXX';
          await expectLater(
            doc.get(docId, idToken: 'tok'),
            throwsA(isA<SyncNetworkException>()),
          );
        },
      );
    });

    test(
      'máy A đẩy lên, máy B trắng kéo về đủ tủ truyện và chỗ đọc dở',
      () async {
        final prefsA = await _activate(a);
        await prefsA.localReadings.record(
          kMetruyenChuSource,
          book: _book('b1', name: 'Kiếm Đế', chapters: 200),
          chapterId: 'c30',
          chapterIndex: 30,
        );
        await prefsA.progress.save(
          kMetruyenChuSource,
          bookId: 'b1',
          chapterId: 'c30',
          spot: const ReadingSpot(offset: 1234.5, ratio: 0.5, layout: _layout),
        );
        final pushA = await SyncService.instance.enableWith(code);
        expect(pushA.pushed, isTrue);
        expect(_cloud.docs, hasLength(1));
        expect(_cloud.docs.keys.single, code.docId);
        _park(a);

        final prefsB = await _activate(b);
        expect(prefsB.localReadings.all(), isEmpty);
        final pullB = await SyncService.instance.enableWith(code);

        expect(pullB.pulled.readings, 1);
        expect(pullB.pulled.chapters, 1);
        expect(
          prefsB.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
          30,
        );
        expect(
          prefsB.localReadings.progress(kMetruyenChuSource, 'b1')?.book.name,
          'Kiếm Đế',
        );
        expect(
          prefsB.progress
              .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c30')
              ?.offset,
          1234.5,
        );
        // Cài đặt là chuyện riêng từng máy -> không bị máy kia đè.
        expect(pullB.pulled.settingsRestored, isFalse);
      },
    );

    test('máy đọc xa hơn không bị dữ liệu cũ trên mạng kéo lùi', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c5',
        chapterIndex: 5,
      );
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c50',
        chapterIndex: 50,
      );
      final result = await SyncService.instance.enableWith(code);

      expect(result.pulled.readings, 0, reason: 'trên mạng cũ hơn');
      expect(
        prefsB.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        50,
      );
      expect(result.pushed, isTrue, reason: 'B phải đẩy phần mới của nó lên');
      _park(b);

      // A quay lại -> nhận chương 50 của B.
      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        prefsA2.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        50,
      );
    });

    test(
      'hai máy đọc hai truyện khác nhau -> vòng sau cả hai có đủ hai truyện',
      () async {
        final prefsA = await _activate(a);
        await prefsA.localReadings.record(
          kMetruyenChuSource,
          book: _book('b1', name: 'Truyện A'),
          chapterId: 'c1',
          chapterIndex: 1,
        );
        await SyncService.instance.enableWith(code);
        _park(a);

        final prefsB = await _activate(b);
        await prefsB.localReadings.record(
          kMetruyenChuSource,
          book: _book('b2', name: 'Truyện B'),
          chapterId: 'c1',
          chapterIndex: 1,
        );
        await SyncService.instance.enableWith(code);
        expect(prefsB.localReadings.all(), hasLength(2));
        _park(b);

        final prefsA2 = await _activate(a);
        await SyncService.instance.syncNow();
        expect(prefsA2.localReadings.all(), hasLength(2));
      },
    );

    test('không có gì mới thì không ghi lên mạng nữa', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await SyncService.instance.enableWith(code);
      expect(_cloud.writes, 1);

      final second = await SyncService.instance.syncNow();
      expect(second.pushed, isFalse);
      expect(_cloud.writes, 1, reason: 'dấu vân tay chặn lượt ghi thừa');

      // Đọc thêm một chương -> lại phải đẩy.
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c2',
        chapterIndex: 2,
      );
      final third = await SyncService.instance.syncNow();
      expect(third.pushed, isTrue);
      expect(_cloud.writes, 2);
    });

    test('nội dung bay lên mạng đã được mã hoá — không lộ tên truyện', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1', name: 'Kiếm Đế Bí Mật'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await SyncService.instance.enableWith(code);

      expect(_cloud.writtenBodies, hasLength(1));
      final body = _cloud.writtenBodies.single;
      expect(body, isNot(contains('Kiếm Đế Bí Mật')));
      expect(body, isNot(contains('metruyen_moi.backup')));
      // Mã đồng bộ cũng không được đi kèm — chỉ có bản băm của nó làm tên doc.
      expect(body, isNot(contains(code.normalized)));
      expect(
        base64.decode(_cloud.docs[code.docId]!['blob'] as String).length,
        greaterThan(SyncCrypto.ivLength),
      );
    });

    test('máy gõ sai mã thì không mở được dữ liệu, báo lỗi rõ', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await SyncService.instance.enableWith(code);
      _park(a);

      // Máy B dùng *đúng* docId (nghĩa là gõ đúng mã) nhưng ta thay blob bằng
      // gói của một mã khác -> giống hệt tình huống đụng phải dữ liệu lạ.
      _cloud.docs[code.docId]!['blob'] = SyncCrypto.seal(
        '{}',
        SyncCode.generate().keyBytes,
      );

      await _activate(b);
      await expectLater(
        SyncService.instance.enableWith(code),
        throwsA(isA<SyncCryptoException>()),
      );
      expect(SyncService.instance.status.value.phase, SyncPhase.error);
      expect(SyncService.instance.status.value.message, contains('mã đồng bộ'));
    });

    test('token hết hạn giữa chừng -> tự làm mới và chạy tiếp', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      _cloud.expireNext = 1; // lượt GET đầu bị 401

      final result = await SyncService.instance.enableWith(code);

      expect(result.pushed, isTrue, reason: 'thử lại rồi chạy trọn lượt');
      expect(_cloud.reads, 1);
      expect(_cloud.writes, 1);
    });

    test('lần sau dùng lại phiên cũ, không đẻ thêm user ẩn danh', () async {
      await _activate(a);
      await SyncService.instance.enableWith(code);
      expect(_cloud.anonymousSignUps, 1);
      _park(a);

      // Mở lại app trên đúng máy đó.
      await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        _cloud.anonymousSignUps,
        1,
        reason: 'phải xài refresh token đã lưu',
      );
      expect(_cloud.refreshes, greaterThanOrEqualTo(1));
    });

    test('tắt đồng bộ chỉ quên mã, không đụng tới truyện đang đọc', () async {
      final prefsA = await _activate(a);
      await prefsA.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await SyncService.instance.enableWith(code);
      expect(SyncService.instance.enabled, isTrue);

      await SyncService.instance.disable();

      expect(SyncService.instance.enabled, isFalse);
      expect(SyncService.instance.status.value.phase, SyncPhase.off);
      expect(prefsA.localReadings.all(), hasLength(1));
      expect(_cloud.docs, hasLength(1), reason: 'máy khác vẫn đang dùng');
    });

    test('chưa bật thì hẹn giờ không làm gì và syncNow báo lỗi', () async {
      await _activate(a);
      SyncService.instance.schedule(); // không được ném, không được gọi mạng
      await expectLater(
        SyncService.instance.syncNow(),
        throwsA(isA<SyncNetworkException>()),
      );
      expect(_cloud.writes, 0);
      expect(_cloud.reads, 0);
    });
  });

  /// Nguồn chết là chết ở **mọi máy** — nên danh sách đã ẩn đi theo đồng bộ,
  /// khác với cỡ chữ hay nền (chuyện riêng từng máy). Cái khó nằm ở lượt *hiện
  /// lại*: trộn kiểu hợp hai tập thì máy kia sẽ ẩn lại ở vòng sau và người dùng
  /// không bao giờ bỏ ẩn được.
  group('đồng bộ nguồn đã ẩn', () {
    late SyncCode code;
    late _Device a;
    late _Device b;

    /// Hai nguồn không phải nguồn đang dùng (nguồn đang dùng không ẩn được).
    final dead = SourceRegistry.all
        .where((s) => s.id != SourceRegistry.fallback.id)
        .take(2)
        .toList();

    setUp(() {
      code = SyncCode.generate();
      a = _Device('A');
      b = _Device('B');
    });

    test('A ẩn một nguồn, B kéo về là mất nguồn đó khỏi danh sách', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0].id, true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      final pull = await SyncService.instance.enableWith(code);

      expect(pull.pulled.hiddenSources, 1);
      expect(pull.pulled.summary, contains('1 nguồn đã ẩn'));
      expect(prefsB.hiddenSources, {dead[0].id});
      expect(
        prefsB.visibleSources.map((s) => s.id),
        isNot(contains(dead[0].id)),
      );
      // Cài đặt còn lại vẫn là chuyện riêng của B.
      expect(pull.pulled.settingsRestored, isFalse);
    });

    test('B hiện lại thì A cũng hiện lại, không bị ẩn lại vòng sau', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0].id, true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await SyncService.instance.enableWith(code);
      await prefsB.setSourceHidden(dead[0].id, false);
      await SyncService.instance.syncNow();
      expect(prefsB.hiddenSources, isEmpty);
      _park(b);

      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        prefsA2.hiddenSources,
        isEmpty,
        reason: 'lượt hiện lại phải thắng',
      );
      _park(a);

      // Vòng nữa: cả hai máy phải đứng yên chứ không kéo qua kéo lại.
      final prefsB2 = await _activate(b);
      await SyncService.instance.syncNow();
      expect(prefsB2.hiddenSources, isEmpty);
    });

    test('hai máy ẩn hai nguồn khác nhau thì gộp lại đủ cả hai', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0].id, true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.setSourceHidden(dead[1].id, true);
      await SyncService.instance.enableWith(code);
      expect(prefsB.hiddenSources, {dead[0].id, dead[1].id});
      _park(b);

      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(prefsA2.hiddenSources, {dead[0].id, dead[1].id});
    });

    test('nguồn máy kia ẩn mà máy này đang dùng thì vẫn hiện ra', () async {
      // Không có luật này thì B mất luôn dòng đang chọn và hết đường đổi nguồn.
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0].id, true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.saveSource(dead[0]);
      await SyncService.instance.enableWith(code);

      expect(prefsB.hiddenSources, {dead[0].id});
      expect(prefsB.visibleSources.map((s) => s.id), contains(dead[0].id));
    });

    test('không có gì đổi thì không ghi thêm lên Firestore', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0].id, true);
      await SyncService.instance.enableWith(code);
      final writes = _cloud.writes;

      await SyncService.instance.syncNow();
      expect(
        _cloud.writes,
        writes,
        reason: 'gói không đổi -> khỏi tốn lượt ghi',
      );
    });
  });
}
