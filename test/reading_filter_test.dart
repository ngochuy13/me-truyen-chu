import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/pages/reading/reading_filter.dart';
import 'package:metruyen_moi/pages/reading_page.dart';
import 'package:metruyen_moi/services/aggregate/source_api_pool.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Một mục "Đang đọc": đang ở chương [at], nguồn có [latest] chương, lần đọc
/// trước nguồn có [seen] chương (seen < latest = có chương mới).
Reading _reading(
  String name, {
  required int at,
  required int latest,
  int? seen,
  String source = 'a',
}) => Reading(
  bookId: name,
  chapterId: 'c$at',
  chapterIndex: at,
  updatedAt: null,
  source: source,
  seenLatest: seen ?? latest,
  book: Story.fromStore({'id': name, 'name': name, 'latest': latest}),
);

List<String> _names(List<Reading> list) => [for (final r in list) r.bookId];

void main() {
  // Thứ tự vào = thứ tự kho: đọc gần nhất trước.
  final list = [
    _reading('Kiếm Đế', at: 10, latest: 100), // đọc dở
    _reading('Tà Đế', at: 100, latest: 100, source: 'b'), // đọc hết
    _reading('Ma Đế', at: 90, latest: 100, seen: 95), // 5 chương mới
    _reading('Âm Đế', at: 0, latest: 0), // nguồn không cho tổng số chương
    _reading('Bá Đế', at: 50, latest: 100, seen: 80), // 20 chương mới
  ];

  group('ReadingFilter', () {
    test('mặc định giữ nguyên danh sách và thứ tự', () {
      const f = ReadingFilter();
      expect(f.isActive, isFalse);
      expect(_names(f.apply(list)), _names(list));
    });

    test('lọc theo tiến độ', () {
      List<String> by(ReadingProgressFilter p) =>
          _names(ReadingFilter(progress: p).apply(list));

      expect(by(ReadingProgressFilter.fresh), ['Ma Đế', 'Bá Đế']);
      expect(by(ReadingProgressFilter.unfinished), [
        'Kiếm Đế',
        'Ma Đế',
        'Bá Đế',
      ]);
      // Không biết tổng số chương (Âm Đế) thì không tính là đã đọc hết.
      expect(by(ReadingProgressFilter.finished), ['Tà Đế']);
    });

    test('lọc theo nguồn, kết hợp với tiến độ', () {
      expect(_names(const ReadingFilter(source: 'b').apply(list)), ['Tà Đế']);
      expect(
        _names(
          const ReadingFilter(
            source: 'a',
            progress: ReadingProgressFilter.finished,
          ).apply(list),
        ),
        isEmpty,
      );
    });

    test(
      'xếp theo chương mới: nhiều trước, hoà thì giữ đọc gần nhất trước',
      () {
        final names = _names(
          const ReadingFilter(sort: ReadingSort.fresh).apply(list),
        );
        expect(names.take(2), ['Bá Đế', 'Ma Đế']);
        // Ba truyện không có chương mới giữ nguyên thứ tự kho.
        expect(names.skip(2), ['Kiếm Đế', 'Tà Đế', 'Âm Đế']);
      },
    );

    test('xếp theo tên', () {
      final names = _names(
        const ReadingFilter(sort: ReadingSort.name).apply(list),
      );
      expect(names.first, 'Bá Đế');
      expect(names, hasLength(list.length));
    });

    test('readingSourcesOf: không trùng, giữ thứ tự xuất hiện', () {
      expect(readingSourcesOf(list), ['a', 'b']);
    });
  });

  testWidgets('tab Đang đọc: bấm pill lọc rồi Xoá lọc', (tester) async {
    Map<String, dynamic> entry(String id, int at, int latest, int seen) => {
      'source': SourceRegistry.fallback.id,
      'bookId': id,
      'chapterId': 'c$at',
      'chapterIndex': at,
      'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
      'seenLatest': seen,
      'book': {'id': id, 'name': id, 'latest': latest},
    };
    SharedPreferences.setMockInitialValues({
      'local_readings': jsonEncode([
        entry('Kiếm Đế', 10, 100, 100),
        entry('Ma Đế', 90, 100, 95),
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

    expect(find.text('Kiếm Đế'), findsOneWidget);
    expect(find.text('Ma Đế'), findsOneWidget);

    await tester.tap(find.text('Có chương mới · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Kiếm Đế'), findsNothing);
    expect(find.text('Ma Đế'), findsOneWidget);

    // Hàng pill cuộn ngang — pill cuối nằm ngoài khung, phải cuộn tới trước.
    await tester.ensureVisible(find.text('Đã đọc hết · 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã đọc hết · 0'));
    await tester.pumpAndSettle();
    expect(find.text('Không có truyện nào khớp bộ lọc.'), findsOneWidget);

    await tester.tap(find.text('Xoá lọc'));
    await tester.pumpAndSettle();
    expect(find.text('Kiếm Đế'), findsOneWidget);
    expect(find.text('Ma Đế'), findsOneWidget);
  });
}
