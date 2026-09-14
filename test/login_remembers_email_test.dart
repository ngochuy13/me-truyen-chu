import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/pages/account/login_form.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Biểu mẫu đăng nhập hiện ra rất thường xuyên (token sống một giờ, hầu hết
/// nguồn không gia hạn được) nên email của lần trước phải được điền sẵn — và
/// hai ô phải khai báo autofillHints, nếu không Keychain/Autofill của hệ điều
/// hành sẽ không bao giờ mời lưu mật khẩu.
void main() {
  Future<Prefs> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return Prefs.load();
  }

  Future<void> pumpForm(WidgetTester tester, AuthController auth) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LoginForm(auth: auth, canRegister: true),
          ),
        ),
      );

  testWidgets('điền sẵn email đã đăng nhập lần trước của nguồn', (
    WidgetTester tester,
  ) async {
    final api = MeTruyenApi();
    final prefs = await prefsWith({});
    await prefs.saveLoginEmail(api.source, 'doc.gia@example.com');
    final auth = AuthController(api: api, prefs: prefs);

    await pumpForm(tester, auth);

    expect(find.text('doc.gia@example.com'), findsOneWidget);
    api.dispose();
  });

  testWidgets('chưa từng đăng nhập thì ô Email để trống', (
    WidgetTester tester,
  ) async {
    final api = MeTruyenApi();
    final auth = AuthController(api: api, prefs: await prefsWith({}));

    await pumpForm(tester, auth);

    final email = tester.widget<TextField>(find.byType(TextField).first);
    expect(email.controller?.text, isEmpty);
    api.dispose();
  });

  testWidgets('hai ô khai báo autofillHints cho Keychain', (
    WidgetTester tester,
  ) async {
    final api = MeTruyenApi();
    final auth = AuthController(api: api, prefs: await prefsWith({}));

    await pumpForm(tester, auth);

    expect(find.byType(AutofillGroup), findsOneWidget);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.first.autofillHints, contains(AutofillHints.username));
    expect(fields.last.autofillHints, contains(AutofillHints.password));
    api.dispose();
  });
}
