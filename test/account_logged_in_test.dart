import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/pages/settings/account_section.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Auth giả lập trạng thái ĐÃ đăng nhập (widget test không gọi mạng thật được).
class _LoggedInAuth extends AuthController {
  _LoggedInAuth({required super.api, required super.prefs});

  @override
  bool get isLoggedIn => true;

  @override
  AppUser? get user => const AppUser(
    id: 'u1',
    name: 'Người đọc',
    email: 'test@example.com',
    avatar: null,
    level: 3,
    rank: 'Đồng',
    isPremium: false,
  );
}

/// Tái hiện "đăng nhập xong bị treo": hồ sơ đã đăng nhập từng lồng `ListView`
/// trong `ListView` ngoài -> viewport unbounded.
///
/// Rủi ro này TĂNG sau khi gộp về tab Cài đặt: khối Tài khoản giờ *luôn* nằm
/// trong ListView của trang, nên test dựng đúng cảnh đó.
void main() {
  testWidgets('Khối Tài khoản trong ListView, đã đăng nhập, không lỗi bố cục', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    final api = MeTruyenApi();
    final auth = _LoggedInAuth(api: api, prefs: prefs);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [AccountSection(auth: auth, api: api)],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull, reason: 'lỗi bố cục khi đã login');
    expect(find.text('Người đọc'), findsOneWidget);

    // "Đăng xuất" nằm cuối hồ sơ.
    await tester.scrollUntilVisible(
      find.text('Đăng xuất'),
      300,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Đăng xuất'), findsOneWidget);

    api.dispose();
  });
}
