import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/pages/source_page.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

const _hideTip = 'Ẩn nguồn này khỏi danh sách';
const _showTip = 'Hiện lại nguồn này';

/// Dựng tab Nguồn với prefs trắng, đang ở nguồn mặc định.
Future<Prefs> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await Prefs.load();
  final api = MeTruyenApi();
  await tester.pumpWidget(
    MaterialApp(
      home: SourcePage(api: api, prefs: prefs),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

/// Gõ vào ô lọc để chỉ còn đúng một nguồn trên màn — danh sách gần 40 nguồn,
/// tile cần tìm nằm ngoài viewport thì không tap được.
Future<void> _filter(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(TextField), q);
  await tester.pumpAndSettle();
}

void main() {
  final current = SourceRegistry.fallback;
  final other = SourceRegistry.all.firstWhere((s) => s.id != current.id);

  testWidgets('ẩn một nguồn thì nó rời danh sách, Hoàn tác lấy lại về ngay', (
    tester,
  ) async {
    final prefs = await _pump(tester);
    await _filter(tester, other.host);
    expect(find.text(other.label), findsOneWidget);

    await tester.tap(find.byTooltip(_hideTip));
    await tester.pumpAndSettle();

    expect(prefs.hiddenSources, {other.id});
    expect(find.text(other.label), findsNothing);
    expect(find.text('Không có nguồn nào khớp.'), findsOneWidget);

    // Bấm nhầm nút mắt là chuyện thường — lối về phải nằm ngay đó.
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();

    expect(prefs.hiddenSources, isEmpty);
    expect(find.text(other.label), findsOneWidget);
  });

  testWidgets('nguồn đang dùng không có nút ẩn', (tester) async {
    // Ẩn nốt nguồn đang dùng là tự nhốt mình: dòng đang chọn biến mất và không
    // còn đường đổi sang nguồn khác.
    await _pump(tester);
    await _filter(tester, current.host);
    expect(find.text(current.label), findsOneWidget);
    expect(find.byTooltip(_hideTip), findsNothing);
  });

  testWidgets('"Xem" mở lại nhóm đã ẩn để hiện từng nguồn', (tester) async {
    final prefs = await _pump(tester);
    await _filter(tester, other.host);
    await tester.tap(find.byTooltip(_hideTip));
    await tester.pumpAndSettle();

    expect(find.text('Đang ẩn 1 nguồn'), findsOneWidget);
    await tester.tap(find.text('Xem'));
    await tester.pumpAndSettle();

    expect(find.text(other.label), findsOneWidget);
    await tester.tap(find.byTooltip(_showTip));
    await tester.pumpAndSettle();

    expect(prefs.hiddenSources, isEmpty);
    expect(find.text('Đang ẩn 1 nguồn'), findsNothing);
  });

  testWidgets('nguồn đã ẩn từ lần mở trước không hiện lại ở lần mở sau', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    await prefs.setSourceHidden(other.id, true);
    await tester.pumpWidget(
      MaterialApp(
        home: SourcePage(api: MeTruyenApi(), prefs: prefs),
      ),
    );
    await tester.pumpAndSettle();

    await _filter(tester, other.host);
    expect(find.text(other.label), findsNothing);
    expect(find.text('Xem nguồn đã ẩn'), findsOneWidget);
  });
}
