import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

import 'support/fake_backend.dart';

/// Vì sao đăng nhập "mau hết hạn" trên điện thoại: iOS kill app nền liên tục
/// nên mỗi lần mở lại là một lần khôi phục phiên, và trước đây mỗi lần đó chỉ
/// biết đợi ăn 401 rồi xoá phiên **không một lời giải thích**.
///
/// Bài này canh ba thứ: đọc được hạn từ JWT, làm mới **trước** khi token chết,
/// và khi hết cách thì nói ra lý do thay vì lặng lẽ đăng xuất.
void main() {
  late Prefs prefs;

  String jwtExpiringAt(DateTime at) {
    String seg(Map<String, dynamic> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    return '${seg({'alg': 'none'})}.'
        '${seg({'exp': at.millisecondsSinceEpoch ~/ 1000})}.sig';
  }

  const user = AppUser(
    id: 'uid',
    name: 'Ai đó',
    email: 'a@b.c',
    avatar: null,
    level: 1,
    rank: '',
    isPremium: false,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  group('Session đọc hạn từ token', () {
    test('token JWT -> biết chính xác lúc nào hết hạn', () {
      final at = DateTime.now().add(const Duration(hours: 1));
      final s = Session(
        token: jwtExpiringAt(at),
        refreshToken: 'r',
        userId: 'u',
      );

      expect(s.expiresAt, isNotNull);
      expect(s.expiresAt!.difference(at).inSeconds.abs(), lessThanOrEqualTo(1));
      expect(s.isExpired, isFalse);
      expect(s.needsRenew, isFalse);
    });

    test('token đục (Laravel Sanctum) -> không đoán hạn', () {
      const s = Session(token: 'opaque-token', refreshToken: '', userId: 'u');

      expect(s.expiresAt, isNull);
      expect(
        s.isExpired,
        isFalse,
        reason: 'không biết thì không được kết luận',
      );
      expect(s.needsRenew, isFalse);
    });

    test('sắp hết hạn -> tới lúc làm mới, chưa phải đã chết', () {
      final s = Session(
        token: jwtExpiringAt(DateTime.now().add(const Duration(minutes: 2))),
        refreshToken: 'r',
        userId: 'u',
      );

      expect(s.needsRenew, isTrue);
      expect(s.isExpired, isFalse);
    });
  });

  group('AuthController khi khôi phục phiên', () {
    Future<AuthController> authWith(
      NovelSource source, {
      required String token,
    }) async {
      await prefs.saveSession(
        source,
        Session(token: token, refreshToken: 'ref', userId: 'uid'),
      );
      final api = MeTruyenApi(source: source);
      addTearDown(api.dispose);
      return AuthController(api: api, prefs: prefs);
    }

    test(
      'token sắp chết + nguồn làm mới được -> gia hạn rồi vào bình thường',
      () async {
        var refreshed = 0;
        var accountCalls = 0;
        final source = fakeSource(
          id: 'firebase-like',
          build: () => FakeBackend(
            onRefresh: () async {
              refreshed++;
              return true;
            },
            onAccount: () async {
              accountCalls++;
              return user;
            },
          ),
        );
        final auth = await authWith(
          source,
          token: jwtExpiringAt(DateTime.now().add(const Duration(minutes: 2))),
        );

        await auth.restore();

        expect(refreshed, 1, reason: 'làm mới trước, không đợi ăn 401');
        expect(accountCalls, 1);
        expect(auth.isLoggedIn, isTrue);
        expect(auth.sessionExpired, isFalse);
      },
    );

    test(
      'token đã chết + nguồn không gia hạn được -> báo hết hạn, khỏi gọi mạng',
      () async {
        var accountCalls = 0;
        final source = fakeSource(
          id: 'sanctum-like',
          build: () => FakeBackend(
            onAccount: () async {
              accountCalls++;
              return user;
            },
          ),
        );
        final auth = await authWith(
          source,
          token: jwtExpiringAt(
            DateTime.now().subtract(const Duration(minutes: 1)),
          ),
        );

        await auth.restore();

        expect(
          accountCalls,
          0,
          reason: 'gọi tiếp chỉ tốn một request chắc chắn 401',
        );
        expect(auth.isLoggedIn, isFalse);
        expect(auth.sessionExpired, isTrue, reason: 'phải nói ra lý do');
        expect(prefs.session(source), isNull);
      },
    );

    test('token đục vẫn đi đường cũ: cứ gọi, để máy chủ phán', () async {
      var accountCalls = 0;
      final source = fakeSource(
        id: 'opaque',
        build: () => FakeBackend(
          onAccount: () async {
            accountCalls++;
            return user;
          },
        ),
      );
      final auth = await authWith(source, token: 'opaque-token');

      await auth.restore();

      expect(accountCalls, 1);
      expect(auth.isLoggedIn, isTrue);
    });

    test(
      'máy chủ từ chối (401) -> đánh dấu hết hạn chứ không xoá câm lặng',
      () async {
        final source = fakeSource(
          id: 'rejects',
          build: () => FakeBackend(
            onAccount: () async =>
                throw const ApiException('Hết hạn.', statusCode: 401),
          ),
        );
        final auth = await authWith(source, token: 'opaque-token');

        await auth.restore();

        expect(auth.sessionExpired, isTrue);
        expect(prefs.session(source), isNull);
      },
    );

    test('tự bấm đăng xuất thì không phải "hết hạn"', () async {
      final source = fakeSource(
        id: 'rejects-2',
        build: () => FakeBackend(
          onAccount: () async =>
              throw const ApiException('Hết hạn.', statusCode: 401),
        ),
      );
      final auth = await authWith(source, token: 'opaque-token');
      await auth.restore();
      expect(auth.sessionExpired, isTrue);

      await auth.logout();

      expect(auth.sessionExpired, isFalse);
    });
  });
}
