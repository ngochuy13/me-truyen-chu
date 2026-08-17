import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/pages/account_page.dart';
import 'package:metruyen_moi/pages/source_page.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// `SourceCapabilities` phải thật sự điều khiển UI, không phải khai cho vui —
/// MeTruyenCV không có API đăng ký nên màn Tài khoản không được mời đăng ký.
void main() {
  Future<void> pumpAccount(WidgetTester tester, NovelSource source) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    final api = MeTruyenApi(source: source);
    addTearDown(api.dispose);

    await tester.pumpWidget(MaterialApp(
      home: AccountPage(
        auth: AuthController(api: api, prefs: prefs),
        api: api,
      ),
    ));
    await tester.pump();
  }

  testWidgets('nguồn có register -> hiện lối đăng ký', (tester) async {
    await pumpAccount(tester, kMetruyenChuSource);

    expect(find.text('Chưa có tài khoản? Đăng ký'), findsOneWidget);
  });

  testWidgets('nguồn không register -> ẩn lối đăng ký', (tester) async {
    await pumpAccount(tester, kMetruyenCvSource);

    expect(find.text('Chưa có tài khoản? Đăng ký'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
  });

  testWidgets('tab Nguồn truyện liệt kê đủ danh bạ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    final api = MeTruyenApi(source: SourceRegistry.fallback);
    addTearDown(api.dispose);

    await tester.pumpWidget(MaterialApp(
      home: SourcePage(api: api, prefs: prefs),
    ));
    await tester.pump();

    // Danh sách nguồn dài cuộn trong ListView, nên quét dần xuống chứ không
    // trông cậy toàn bộ tile hiện hết một lúc.
    for (final s in SourceRegistry.all) {
      await tester.scrollUntilVisible(
        find.text(s.label),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(s.label), findsOneWidget, reason: 'thiếu ${s.id}');
    }
  });
}
