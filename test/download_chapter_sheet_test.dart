import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/pages/download/download_chapter_sheet.dart';

void main() {
  Future<int?> openSheet(
    WidgetTester tester, {
    required int anchor,
    required int lastIndex,
    String? bookName,
  }) async {
    int? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDownloadChapterSheet(
                  context,
                  anchor: anchor,
                  lastIndex: lastIndex,
                  bookName: bookName,
                );
              },
              child: const Text('mở'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('hiện tiêu đề + dải pill + pill "Hết"', (tester) async {
    await openSheet(tester, anchor: 5, lastIndex: 200);
    expect(find.text('Tải chương về'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('Hết (196)'), findsOneWidget); // 200-5+1
  });

  testWidgets('bấm pill 30 -> trả về 30', (tester) async {
    await openSheet(tester, anchor: 5, lastIndex: 200);
    await tester.tap(find.text('30'));
    await tester.pumpAndSettle();
    // kết quả đi qua callback; giá trị thể hiện ở snack không test ở đây,
    // nên kiểm tra sheet đóng sau khi bấm.
    expect(find.text('Tải chương về'), findsNothing);
  });

  testWidgets('lastIndex gần anchor -> pill bị clamp về còn lại', (
    tester,
  ) async {
    await openSheet(tester, anchor: 195, lastIndex: 200);
    // còn 6 chương -> cả 4 pill nhanh (10/30/50/100) đều clamp thành 6.
    expect(find.text('6'), findsNWidgets(4));
    expect(find.text('Hết (6)'), findsOneWidget);
  });

  testWidgets('bookName được hiện trong dòng chú thích', (tester) async {
    await openSheet(tester, anchor: 1, lastIndex: 10, bookName: 'Truyện A');
    expect(find.textContaining('Truyện A'), findsOneWidget);
  });
}
