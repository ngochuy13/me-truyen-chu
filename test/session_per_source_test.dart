import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_backend.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Mỗi nguồn là một tài khoản khác nhau. Trước đây chúng dùng chung một chỗ
/// lưu nên đổi nguồn qua lại là mất đăng nhập.
void main() {
  const a = Session(token: 'tok-A', refreshToken: 'ref-A', userId: 'uid-A');
  const b = Session(token: 'tok-B', refreshToken: '', userId: 'uid-B');

  late Prefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  test('phiên hai nguồn không đè lên nhau', () async {
    await prefs.saveSession(kMetruyenChuSource, a);
    await prefs.saveSession(kMetruyenCvSource, b);

    expect(prefs.session(kMetruyenChuSource)?.token, 'tok-A');
    expect(prefs.session(kMetruyenChuSource)?.refreshToken, 'ref-A');
    expect(prefs.session(kMetruyenCvSource)?.token, 'tok-B');
    expect(prefs.session(kMetruyenCvSource)?.userId, 'uid-B');
  });

  test('đăng xuất nguồn này không đá văng nguồn kia', () async {
    await prefs.saveSession(kMetruyenChuSource, a);
    await prefs.saveSession(kMetruyenCvSource, b);

    await prefs.clearSession(kMetruyenCvSource);

    expect(prefs.session(kMetruyenCvSource), isNull);
    expect(prefs.session(kMetruyenChuSource)?.token, 'tok-A');
  });

  test('chưa đăng nhập -> null', () {
    expect(prefs.session(kMetruyenChuSource), isNull);
  });

  test(
    'cookie phiên nguồn web login không nằm trong SharedPreferences',
    () async {
      await prefs.saveSession(
        kTruyenDocVietSource,
        const Session(token: 'cookie', refreshToken: '', userId: 'uid'),
      );
      // Token (cookie) đi secure storage, không rơi vào prefs plaintext.
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('auth_token_truyendocviet'), isNull);
      expect(sp.getString('auth_refresh_token_truyendocviet'), '');
      expect(sp.getString('auth_user_id_truyendocviet'), 'uid');
    },
  );
}
