import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/truyendichfull/truyendichfull_backend.dart';

Story _book(String id, {String name = 'Truyện', int chapters = 100}) => Story(
  id: id,
  name: name,
  slug: '',
  synopsis: '',
  author: 'Ai đó',
  statusName: 'Đang ra',
  latestIndex: chapters,
  chapterCount: chapters,
  poster: const Poster(url: 'https://x/cover.jpg'),
);

/// Nguồn không đồng bộ máy chủ vẫn phải có "Đang đọc" nhờ lưu cục bộ — để trải
/// nghiệm giống các nguồn kia.
void main() {
  late Prefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  group('LocalReadingsStore', () {
    test('ghi rồi đọc lại đúng truyện + chương', () async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1', name: 'Kiếm Đế', chapters: 200),
        chapterId: 'c5',
        chapterIndex: 5,
      );

      final list = prefs.localReadings.list(kTruyenDichFullSource);
      expect(list, hasLength(1));
      expect(list.first.book.name, 'Kiếm Đế');
      expect(list.first.chapterIndex, 5);
      expect(list.first.remaining, 195); // 200 - 5

      final p = prefs.localReadings.progress(kTruyenDichFullSource, 'b1');
      expect(p?.chapterId, 'c5');
    });

    test('đọc tiếp cùng truyện -> cập nhật chương, đưa lên đầu, không nhân đôi',
        () async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b2'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      // Đọc tiếp b1 -> phải nhảy lên đầu với chương mới.
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1'),
        chapterId: 'c9',
        chapterIndex: 9,
      );

      final list = prefs.localReadings.list(kTruyenDichFullSource);
      expect(list, hasLength(2), reason: 'không được nhân đôi b1');
      expect(list.first.bookId, 'b1');
      expect(list.first.chapterIndex, 9);
    });

    test('tách theo nguồn — id trùng không lẫn', () async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1', name: 'A'),
        chapterId: 'c1',
        chapterIndex: 1,
      );

      expect(prefs.localReadings.list(kMetruyenChuSource), isEmpty);
      expect(prefs.localReadings.list(kTruyenDichFullSource), hasLength(1));
    });

    test('vượt hạn mức thì cắt bớt, giữ truyện mới đọc', () async {
      for (var i = 0; i < 220; i++) {
        await prefs.localReadings.record(
          kTruyenDichFullSource,
          book: _book('b$i'),
          chapterId: 'c1',
          chapterIndex: 1,
        );
      }
      final list = prefs.localReadings.list(kTruyenDichFullSource);
      expect(list.length, lessThanOrEqualTo(200));
      expect(list.first.bookId, 'b219', reason: 'mới nhất phải ở đầu');
      expect(
        prefs.localReadings.progress(kTruyenDichFullSource, 'b0'),
        isNull,
        reason: 'truyện cũ nhất bị cắt',
      );
    });
  });

  group('facade route tiến độ đọc', () {
    /// Nguồn có `readingSync` nhưng chưa đăng nhập thì `trackReading` của
    /// backend lặng lẽ no-op. Bản ghi cục bộ là chỗ duy nhất giữ lịch sử —
    /// thiếu nó là khách đọc bao nhiêu cũng mất sạch.
    test('nguồn đồng bộ + chưa đăng nhập: vẫn giữ được lịch sử đọc', () async {
      final api = MeTruyenApi(
        source: kMetruyenChuSource,
        localReadings: prefs.localReadings,
      );
      addTearDown(api.dispose);
      expect(api.can.readingSync, isTrue);
      expect(api.isAuthenticated, isFalse);

      await api.recordReading(_book('b1', name: 'Vô Thượng'), 'c7', 7);

      final readings = await api.fetchReadings();
      expect(readings, hasLength(1), reason: '"Đang đọc" không được rỗng');
      expect(readings.first.book.name, 'Vô Thượng');
      expect(await api.fetchReadings(page: 2), isEmpty);

      final progress = await api.fetchBookProgress('b1');
      expect(progress?.chapterIndex, 7, reason: 'phải mở được "Đọc tiếp"');
      expect(progress?.chapterId, 'c7');
    });

    test('nguồn cục bộ: recordReading -> fetchReadings thấy ngay', () async {
      final api = MeTruyenApi(
        source: kTruyenDichFullSource,
        localReadings: prefs.localReadings,
      );
      addTearDown(api.dispose);
      expect(api.can.readingSync, isFalse);

      await api.recordReading(_book('b1', name: 'Tà Đế'), 'c3', 3);

      final readings = await api.fetchReadings();
      expect(readings, hasLength(1));
      expect(readings.first.book.name, 'Tà Đế');

      final progress = await api.fetchBookProgress('b1');
      expect(progress?.chapterIndex, 3);
    });
  });
}
