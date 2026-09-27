import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/reading.dart';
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

    test(
      'đọc tiếp cùng truyện -> cập nhật chương, đưa lên đầu, không nhân đôi',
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
      },
    );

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

    test('tủ cả nghìn bộ: không cắt bớt mục nào', () async {
      // Tủ thật của người dùng hơn 1000 bộ — từng bị cắt còn 200 là mất dữ liệu.
      await prefs.localReadings.merge(kTruyenDichFullSource, [
        for (var i = 0; i < 1200; i++)
          Reading(
            bookId: 'b$i',
            chapterId: 'c1',
            chapterIndex: 1,
            updatedAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
            book: _book('b$i'),
          ),
      ]);
      // Đọc thêm một chương cũng không được làm rơi mục cũ.
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('moi'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      final list = prefs.localReadings.list(kTruyenDichFullSource);
      expect(list, hasLength(1201));
      expect(list.first.bookId, 'moi', reason: 'mới nhất phải ở đầu');
      expect(
        prefs.localReadings.progress(kTruyenDichFullSource, 'b0'),
        isNotNull,
        reason: 'truyện cũ nhất vẫn còn tiến độ',
      );
    });
  });

  group('danh sách đọc cục bộ dùng chung mọi nguồn', () {
    test('hai nguồn khác nhau cùng nằm trong danh sách chung', () async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1', name: 'A'),
        chapterId: 'c1',
        chapterIndex: 1,
      );
      await prefs.localReadings.record(
        kMetruyenChuSource,
        book: _book('b2', name: 'B'),
        chapterId: 'c1',
        chapterIndex: 1,
      );

      expect(prefs.localReadings.all(), hasLength(2));
      expect(prefs.localReadings.list(kTruyenDichFullSource), hasLength(1));
      expect(prefs.localReadings.list(kMetruyenChuSource), hasLength(1));

      // Cùng bookId ở nguồn khác -> là hai bản ghi riêng (không ghi đè nhau).
      await prefs.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1', name: 'A'),
        chapterId: 'c2',
        chapterIndex: 2,
      );
      expect(prefs.localReadings.all(), hasLength(3));
    });

    test('merge với máy chủ lấy bản mới nhất theo updatedAt', () async {
      await prefs.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1', name: 'Cục bộ'),
        chapterId: 'c3',
        chapterIndex: 3,
      );

      // Bản máy chủ mới hơn -> thay thế.
      await prefs.localReadings.merge(kMetruyenChuSource, [
        Reading(
          bookId: 'b1',
          chapterId: 'c9',
          chapterIndex: 9,
          updatedAt: DateTime.now().add(const Duration(days: 1)),
          book: _book('b1', name: 'Máy chủ'),
        ),
      ]);
      expect(
        prefs.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        9,
      );

      // Bản máy chủ cũ hơn -> giữ nguyên bản cục bộ.
      await prefs.localReadings.merge(kMetruyenChuSource, [
        Reading(
          bookId: 'b1',
          chapterId: 'c1',
          chapterIndex: 1,
          updatedAt: DateTime(2023, 1, 1),
          book: _book('b1', name: 'Cũ'),
        ),
      ]);
      expect(
        prefs.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        9,
      );
    });
  });

  test(
    'di chuyển kho cũ (tách theo nguồn) sang kho chung khi khởi động',
    () async {
      final legacy = jsonEncode([
        {
          'bookId': 'b1',
          'chapterId': 'c5',
          'chapterIndex': 5,
          'updatedAt': '2025-01-01T00:00:00.000',
          'book': _book('b1', name: 'Cũ').toStore(),
        },
      ]);
      SharedPreferences.setMockInitialValues({
        'local_readings_${kTruyenDichFullSource.id}': legacy,
      });
      final p = await Prefs.load();

      final all = p.localReadings.all();
      expect(all, hasLength(1));
      expect(all.first.bookId, 'b1');
      expect(
        all.first.source,
        kTruyenDichFullSource.id,
        reason: 'phải gắn nguồn',
      );
    },
  );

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

  group('ẩn truyện đang đọc', () {
    /// Ghi một truyện rồi giấu nó — bộ dựng cảnh dùng chung cho cả nhóm.
    Future<void> hideB1() async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1', name: 'Kiếm Đế'),
        chapterId: 'c5',
        chapterIndex: 5,
      );
      final ok = await prefs.localReadings.setHidden(
        kTruyenDichFullSource.id,
        'b1',
        true,
      );
      expect(ok, isTrue);
    }

    test('ẩn -> rời danh sách nhưng tiến độ còn nguyên', () async {
      await hideB1();

      expect(prefs.localReadings.all(), isEmpty);
      expect(prefs.localReadings.list(kTruyenDichFullSource), isEmpty);
      expect(prefs.localReadings.hiddenCount, 1);
      expect(prefs.localReadings.hiddenList().single.bookId, 'b1');
      // Giấu chứ không xoá: mở lại truyện vẫn đọc tiếp đúng chỗ cũ.
      expect(
        prefs.localReadings.progress(kTruyenDichFullSource, 'b1')?.chapterIndex,
        5,
      );
      expect(prefs.localReadings.all(includeHidden: true), hasLength(1));
    });

    test('hiện lại -> quay về danh sách', () async {
      await hideB1();
      await prefs.localReadings.setHidden(
        kTruyenDichFullSource.id,
        'b1',
        false,
      );

      expect(prefs.localReadings.all(), hasLength(1));
      expect(prefs.localReadings.hiddenCount, 0);
    });

    test('ẩn/hiện lại truyện không có trong kho -> không đổi gì', () async {
      expect(
        await prefs.localReadings.setHidden(
          kTruyenDichFullSource.id,
          'x',
          true,
        ),
        isFalse,
      );
      // Ẩn hai lần cũng không tính là đổi.
      await hideB1();
      expect(
        await prefs.localReadings.setHidden(
          kTruyenDichFullSource.id,
          'b1',
          true,
        ),
        isFalse,
      );
    });

    test('chấm đỏ "chương mới" không đếm truyện đã ẩn', () async {
      await hideB1();
      await prefs.localReadings.noteLatest(kTruyenDichFullSource.id, 'b1', 140);

      expect(
        prefs.localReadings.all(includeHidden: true).single.freshChapters,
        40,
      );
      expect(prefs.localReadings.freshCount, 0);
    });

    test('lượt soát chương mới bỏ qua truyện đã ẩn', () async {
      await hideB1();
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b2'),
        chapterId: 'c1',
        chapterIndex: 1,
      );

      final due = prefs.localReadings.dueForCheck(
        ttl: const Duration(hours: 1),
      );
      expect(due.map((r) => r.bookId), ['b2']);
    });

    test('đọc lại truyện đã ẩn -> tự hiện lại', () async {
      await hideB1();
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1', name: 'Kiếm Đế'),
        chapterId: 'c9',
        chapterIndex: 9,
      );

      expect(prefs.localReadings.hiddenCount, 0);
      expect(prefs.localReadings.all().single.chapterIndex, 9);
    });

    test('máy kia ẩn -> máy này ẩn theo, tiến độ vẫn tiến', () async {
      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1'),
        chapterId: 'c5',
        chapterIndex: 5,
      );
      // Gói từ máy kia: đọc xa hơn *và* đã giấu truyện này.
      final remote = prefs.localReadings.exportRaw();
      remote.single['chapterIndex'] = 30;
      remote.single['chapterId'] = 'c30';
      remote.single['updatedAt'] = DateTime.now()
          .add(const Duration(minutes: 5))
          .toIso8601String();
      remote.single['hidden'] = true;
      remote.single['hiddenAt'] = DateTime.now().millisecondsSinceEpoch + 1000;

      expect(await prefs.localReadings.mergeRaw(remote), 1);

      // Hai trục độc lập: cờ giấu theo máy kia, tiến độ cũng theo máy kia.
      expect(prefs.localReadings.hiddenCount, 1);
      expect(
        prefs.localReadings.all(includeHidden: true).single.chapterIndex,
        30,
      );
    });

    test(
      'vừa hiện lại ở máy này -> gói cũ của máy kia không giấu lại',
      () async {
        await hideB1();
        // Bản máy kia chụp lúc còn đang giấu.
        final stale = prefs.localReadings.exportRaw();
        await prefs.localReadings.setHidden(
          kTruyenDichFullSource.id,
          'b1',
          false,
        );

        await prefs.localReadings.mergeRaw(stale);

        expect(prefs.localReadings.hiddenCount, 0);
        expect(prefs.localReadings.all(), hasLength(1));
      },
    );

    test('trộn từ máy chủ không làm lộ lại truyện đã giấu', () async {
      await hideB1();
      // Máy chủ của nguồn không biết khái niệm "giấu" — bản nó trả về luôn
      // trống cờ, mà lại mới hơn vì vừa đọc trên web.
      await prefs.localReadings.merge(kTruyenDichFullSource, [
        Reading(
          bookId: 'b1',
          chapterId: 'c40',
          chapterIndex: 40,
          updatedAt: DateTime.now().add(const Duration(minutes: 5)),
          book: _book('b1', name: 'Kiếm Đế'),
          source: kTruyenDichFullSource.id,
        ),
      ]);

      expect(prefs.localReadings.hiddenCount, 1);
      expect(
        prefs.localReadings.all(includeHidden: true).single.chapterIndex,
        40,
      );
    });
  });
}
