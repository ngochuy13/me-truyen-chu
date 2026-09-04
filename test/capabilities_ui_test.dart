import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/pages/settings/account_section.dart';
import 'package:metruyen_moi/pages/source_page.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// `SourceCapabilities` phải thật sự điều khiển UI, không phải khai cho vui —
/// MeTruyenCV không có API đăng ký nên khối Tài khoản trong tab Cài đặt không được mời đăng ký.
void main() {
  Future<void> pumpAccount(WidgetTester tester, NovelSource source) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    final api = MeTruyenApi(source: source);
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // Dựng đúng chỗ thật: khối Tài khoản nằm trong ListView của tab
          // Cài đặt, không còn là một trang riêng.
          body: ListView(
            children: [
              AccountSection(
                auth: AuthController(api: api, prefs: prefs),
                api: api,
              ),
            ],
          ),
        ),
      ),
    );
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

    await tester.pumpWidget(
      MaterialApp(
        home: SourcePage(api: api, prefs: prefs),
      ),
    );
    await tester.pump();

    // Danh sách nguồn dài cuộn trong ListView (dựng lazy theo viewport), nên
    // quét dần xuống đáy, mỗi nấc nhặt các label đang hiện rồi khẳng định đã
    // gặp đủ cả danh bạ — rắn hơn nhiều so với scrollUntilVisible từng item
    // (vốn dễ trượt mục tiêu khi danh bạ dài ngoài 20 nguồn).
    final seen = <String>{};
    // TextField tìm kiếm phía trên cũng là một Scrollable → phải trỏ đúng vào
    // ListView danh sách nguồn, không phải `.first` (nếu không cuộn nhầm ô tìm).
    final list = find
        .descendant(
          of: find.byType(SourcePage),
          matching: find.byType(Scrollable),
        )
        .last;
    final lastLabel = SourceRegistry.all.last.label;
    for (var i = 0; i < 80; i++) {
      for (final s in SourceRegistry.all) {
        if (find.text(s.label).evaluate().isNotEmpty) seen.add(s.id);
      }
      if (seen.contains(SourceRegistry.all.last.id) &&
          find.text(lastLabel).evaluate().isNotEmpty) {
        break; // đã chạm tới nguồn cuối danh bạ — hết để cuộn.
      }
      await tester.drag(list, const Offset(0, -400));
      await tester.pump();
    }
    expect(
      seen,
      containsAll(SourceRegistry.all.map((s) => s.id)),
      reason: 'thiếu nguồn trong danh sách',
    );
  });
}
