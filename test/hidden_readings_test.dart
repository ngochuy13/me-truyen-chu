import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/aggregate/source_api_pool.dart';
import 'package:metruyen_moi/pages/reading_page.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

Map<String, dynamic> _entry(String id, String name) => {
  'source': SourceRegistry.fallback.id,
  'bookId': id,
  'chapterId': 'c1',
  'chapterIndex': 1,
  'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
  'seenLatest': 100,
  'book': {'id': id, 'name': name, 'latest': 100},
};

/// Dựng tab "Đang đọc" với hai truyện sẵn trong kho cục bộ.
Future<Prefs> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'local_readings': jsonEncode([
      _entry('b1', 'Kiếm Đế'),
      _entry('b2', 'Tà Đế'),
    ]),
  });
  final prefs = await Prefs.load();
  final api = MeTruyenApi(localReadings: prefs.localReadings);
  addTearDown(api.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: ReadingPage(
        api: api,
        pool: SourceApiPool(prefs: prefs, primary: api),
        prefs: prefs,
        auth: AuthController(api: api, prefs: prefs),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

/// Vuốt một dòng sang trái để ẩn.
Future<void> _swipeHide(WidgetTester tester, String name) async {
  await tester.drag(find.text(name), const Offset(-500, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('vuốt để ẩn -> truyện rời danh sách, Hoàn tác lấy lại ngay', (
    tester,
  ) async {
    final prefs = await _pump(tester);
    expect(find.text('Kiếm Đế'), findsOneWidget);

    await _swipeHide(tester, 'Kiếm Đế');

    expect(prefs.localReadings.hiddenCount, 1);
    expect(find.text('Kiếm Đế'), findsNothing);
    expect(find.text('Tà Đế'), findsOneWidget);
    expect(find.text('Đang ẩn 1 truyện'), findsOneWidget);

    // Vuốt nhầm là chuyện thường — lối về phải nằm ngay đó.
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();

    expect(prefs.localReadings.hiddenCount, 0);
    expect(find.text('Kiếm Đế'), findsOneWidget);
  });

  testWidgets('mở nhóm đã ẩn ra rồi hiện lại bằng nút mắt', (tester) async {
    final prefs = await _pump(tester);
    await _swipeHide(tester, 'Kiếm Đế');

    await tester.tap(find.text('Xem'));
    await tester.pumpAndSettle();
    expect(find.text('Kiếm Đế'), findsOneWidget);

    await tester.tap(find.byTooltip('Hiện lại'));
    await tester.pumpAndSettle();

    expect(prefs.localReadings.hiddenCount, 0);
    expect(find.text('Kiếm Đế'), findsOneWidget);
  });

  testWidgets('ẩn hết thì màn trống vẫn còn lối vào nhóm đã ẩn', (
    tester,
  ) async {
    await _pump(tester);
    await _swipeHide(tester, 'Kiếm Đế');
    await _swipeHide(tester, 'Tà Đế');

    expect(find.text('Danh sách trống — 2 truyện đang ẩn.'), findsOneWidget);

    await tester.tap(find.text('Xem truyện đã ẩn'));
    await tester.pumpAndSettle();

    expect(find.text('Kiếm Đế'), findsOneWidget);
    expect(find.text('Tà Đế'), findsOneWidget);
  });
}
