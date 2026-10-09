import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:metruyen_moi/pages/web_login_page.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_account_parser.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_backend.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_parser.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_site.dart';

/// Đăng nhập **trên web** của Truyện Đọc Việt: cookie phiên lấy từ WebView
/// được gắn vào request, hồ sơ đọc từ `CurrentMember` của trang SSR, và chương
/// VIP đã mua (`MemberCanReadFull`) không bị coi là khoá.
void main() {
  const cookie = 'sid=abc; _ga=GA1.1';

  const anonymousHome =
      '<script>window.__INITIAL_DATA__ = {"Categories":[]}</script>';
  const memberHome =
      '<script>window.__INITIAL_DATA__ = {"Categories":[],"CurrentMember":'
      // Đúng hình dạng thật: không có `_id`, khoá là `username`.
      '{"username":"huy42","email":"huy@example.com","display_name":"Huy",'
      '"isVip":true,"vip_expire":false,"purchasedBooks":[]}}</script>';

  group('backend', () {
    late TruyenDocVietBackend backend;
    final calls = <http.Request>[];

    setUp(() {
      calls.clear();
      backend = TruyenDocVietBackend(
        site: kTruyenDocVietSite,
        client: MockClient((req) async {
          calls.add(req);
          final loggedIn = req.headers['cookie'] == cookie;
          return http.Response(
            loggedIn ? memberHome : anonymousHome,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      );
    });

    test('chưa có cookie -> fetchAccount báo 401 để app nhắc đăng nhập', () {
      expect(
        backend.fetchAccount(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
    });

    test(
      'có cookie -> gửi kèm request và dựng hồ sơ từ CurrentMember',
      () async {
        backend.restoreSession(token: cookie, refreshToken: '', userId: '');
        final user = await backend.fetchAccount();
        expect(calls.single.headers['cookie'], cookie);
        expect(user.id, 'huy42');
        expect(user.name, 'Huy');
        expect(user.email, 'huy@example.com');
        expect(user.avatar, isNull);
        expect(user.isPremium, isTrue);
      },
    );

    test('token rỗng -> không gửi header cookie', () async {
      backend.restoreSession(token: '', refreshToken: '', userId: '');
      await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
      expect(calls.single.headers.containsKey('cookie'), isFalse);
    });

    test('login/register bằng mật khẩu bị từ chối (API bắt captcha)', () {
      expect(backend.login('a@b.c', 'x'), throwsA(isA<ApiException>()));
      expect(backend.register('a@b.c', 'x'), throwsA(isA<ApiException>()));
    });
  });

  group('parser', () {
    const parser = TruyenDocVietParser();

    test('chương VIP đã có quyền đọc (MemberCanReadFull) không bị khoá', () {
      final cc = parser.chapterContent({
        'PageData': {
          'chapterInfo': {
            '_id': '4180422',
            'ContentOrder': 101,
            'IsVip': true,
            'MemberCanReadFull': true,
            'Description': 'Đoạn một.\nĐoạn hai.',
          },
        },
      }, slug: 'ta-hop-thanh');
      expect(cc['isLocked'], isFalse);
      expect(cc['paragraphs'], ['Đoạn một.', 'Đoạn hai.']);
    });

    test('VIP đã hết hạn (vip_expire) -> không tính là VIP', () {
      final m = const TruyenDocVietAccountParser().member({
        'CurrentMember': {'email': 'x@y.z', 'isVip': true, 'vip_expire': true},
      });
      expect(m['isVip'], isFalse);
      expect(m['id'], 'x@y.z'); // không có username -> dùng email
      expect(m['name'], 'x@y.z'); // không có display_name -> dùng id
    });

    test('khách (không có CurrentMember) -> rỗng', () {
      expect(const TruyenDocVietAccountParser().member(const {}), isEmpty);
    });
  });

  group('WebLoginConfig.isDone', () {
    const config = kTruyenDocVietWebLogin;

    test('còn ở trang đăng nhập/đăng ký/quên mật khẩu -> chưa xong', () {
      for (final path in config.authPaths) {
        expect(config.isDone('https://truyendocviet.shop$path?x=1'), isFalse);
      }
    });

    test('về trang khác của site (kể cả www.) -> xong', () {
      expect(config.isDone('https://truyendocviet.shop/'), isTrue);
      expect(
        config.isDone('https://www.truyendocviet.shop/tai-khoan.html'),
        isTrue,
      );
    });

    test('sang host khác (Google, Facebook…) -> chưa xong', () {
      expect(config.isDone('https://accounts.google.com/o/oauth2'), isFalse);
    });

    test('bỏ dấu / cuối và query khi so đường dẫn', () {
      expect(
        config.isDone('https://truyendocviet.shop/thanh-vien-dang-nhap.html/'),
        isFalse,
      );
      expect(
        config.isDone(
          'https://truyendocviet.shop/thanh-vien-dang-nhap.html?x=1',
        ),
        isFalse,
      );
    });
  });

  test('cookieHeader ghép name=value, bỏ cookie không tên', () {
    const cookies = [
      WebViewCookie(name: 'sid', value: 'abc', domain: '.truyendocviet.shop'),
      WebViewCookie(name: '', value: 'x', domain: '.truyendocviet.shop'),
      WebViewCookie(name: '_ga', value: 'GA1.1', domain: '.truyendocviet.shop'),
    ];
    expect(cookieHeader(cookies), cookie);
  });

  test('cookieHeader chỉ lấy cookie phiên khi có sessionCookieName', () {
    const cookies = [
      WebViewCookie(
        name: 'member_access_token',
        value: 'abc',
        domain: '.truyendocviet.shop',
      ),
      WebViewCookie(name: '_ga', value: 'GA1.1', domain: '.truyendocviet.shop'),
    ];
    expect(
      cookieHeader(cookies, sessionCookieName: 'member_access_token'),
      'member_access_token=abc',
    );
  });
}
