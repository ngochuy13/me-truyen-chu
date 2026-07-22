import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Hai backend là hai tài khoản khác nhau. Trước đây chúng dùng chung một chỗ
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
    await prefs.saveSession(Backend.metruyenchu, a);
    await prefs.saveSession(Backend.lono, b);

    expect(prefs.session(Backend.metruyenchu)?.token, 'tok-A');
    expect(prefs.session(Backend.metruyenchu)?.refreshToken, 'ref-A');
    expect(prefs.session(Backend.lono)?.token, 'tok-B');
    expect(prefs.session(Backend.lono)?.userId, 'uid-B');
  });

  test('đăng xuất nguồn này không đá văng nguồn kia', () async {
    await prefs.saveSession(Backend.metruyenchu, a);
    await prefs.saveSession(Backend.lono, b);

    await prefs.clearSession(Backend.lono);

    expect(prefs.session(Backend.lono), isNull);
    expect(prefs.session(Backend.metruyenchu)?.token, 'tok-A');
  });

  test('chưa đăng nhập -> null', () {
    expect(prefs.session(Backend.metruyenchu), isNull);
  });
}
