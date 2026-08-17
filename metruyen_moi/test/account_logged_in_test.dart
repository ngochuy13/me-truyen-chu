import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/pages/account_page.dart';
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

/// Tái hiện "đăng nhập xong bị treo": tab Tài khoản ở trạng thái đã đăng nhập
/// từng lồng `ListView` (hồ sơ) trong `ListView` ngoài -> viewport unbounded.
void main() {
  testWidgets('Tab Tài khoản sau khi đăng nhập render không lỗi bố cục',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    final api = MeTruyenApi();
    final auth = _LoggedInAuth(api: api, prefs: prefs);

    await tester.pumpWidget(MaterialApp(
      home: AccountPage(auth: auth, api: api, prefs: prefs),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull, reason: 'lỗi bố cục khi đã login');
    expect(find.text('Nguồn truyện'), findsOneWidget);
    expect(find.text('Người đọc'), findsOneWidget);

    // "Đăng xuất" nằm cuối hồ sơ. Trang giờ có 2 khối cuộn riêng (selector nguồn
    // chặn chiều cao + hồ sơ), nên chỉ rõ scrollable của hồ sơ (ListView).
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
