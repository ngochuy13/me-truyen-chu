import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/local_readings.dart';
import 'package:metruyen_moi/services/new_chapters.dart';
import 'package:metruyen_moi/services/source/novel_source.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

Future<LocalReadingsStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return LocalReadingsStore(await SharedPreferences.getInstance());
}

Story _story(String id, {required int latest}) => Story(
  id: id,
  name: 'Truyện $id',
  slug: id,
  synopsis: '',
  author: '',
  statusName: '',
  latestIndex: latest,
  poster: const Poster(),
);

/// Đọc [chapter] của truyện [id] khi truyện đang có [latest] chương.
Future<void> _read(
  LocalReadingsStore store,
  NovelSource source,
  String id, {
  required int chapter,
  required int latest,
}) => store.record(
  source,
  book: _story(id, latest: latest),
  chapterId: 'c$chapter',
  chapterIndex: chapter,
);

/// App biết người dùng đọc tới chương nào nhưng **không bao giờ tự biết truyện
/// đã dài thêm** — phải đi hỏi lại từng nguồn. Hai điều phải đúng: chỉ báo phần
/// *vừa ra* (không phải phần đọc chưa tới), và không bao giờ báo bừa khi chưa
/// có mốc để trừ.
void main() {
  final a = SourceRegistry.fallback;
  final b = SourceRegistry.all.firstWhere((s) => s.id != a.id);

  group('mốc "đã thấy tới đâu"', () {
    test('đọc xong thì mốc bằng số chương lúc đó, chưa có gì mới', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);

      final r = s.all().single;
      expect(r.seenLatest, 100);
      expect(r.freshChapters, 0);
      // Đọc dở giữa truyện dài không phải là "có chương mới".
      expect(r.remaining, 90);
    });

    test('nguồn không cho tổng số chương thì giữ mốc cũ', () async {
      // Nếu để mốc tụt về 0, lượt soát sau phải dựng lại mốc từ đầu và im lặng
      // mất một vòng — chương mới ra trong lúc đó không ai báo.
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);
      await _read(s, a, 'x', chapter: 11, latest: 0);
      expect(s.all().single.seenLatest, 100);
    });

    test('chưa có mốc thì không bao giờ báo chương mới', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 0);
      expect(s.all().single.freshChapters, 0);
    });

    test('mốc đi theo file sao lưu sang máy khác', () async {
      final s1 = await _store();
      await _read(s1, a, 'x', chapter: 10, latest: 100);

      final s2 = await _store();
      expect(await s2.mergeRaw(s1.exportRaw()), 1);
      expect(s2.all().single.seenLatest, 100);
    });
  });

  group('ghi kết quả hỏi nguồn', () {
    test('lần đầu biết tổng số chương thì lấy làm mốc, không báo', () async {
      // Không có mốc mà báo thì hoá ra báo cả những chương vốn nằm đó từ trước.
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 0);

      expect(await s.noteLatest(a.id, 'x', 250), isFalse);
      expect(s.all().single.seenLatest, 250);
      expect(s.all().single.freshChapters, 0);
    });

    test('nguồn ra thêm chương thì báo đúng số vừa ra', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);

      expect(await s.noteLatest(a.id, 'x', 103), isTrue);
      final r = s.all().single;
      expect(r.freshChapters, 3);
      expect(r.remaining, 93); // chưa đọc tới vẫn tính riêng
    });

    test('hỏi lại mà số không đổi thì thôi', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);
      expect(await s.noteLatest(a.id, 'x', 100), isFalse);
      expect(s.all().single.freshChapters, 0);
    });

    test('hỏi hụt (site lỗi) không đụng vào số liệu', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);
      await s.noteLatest(a.id, 'x', 103);

      expect(await s.noteLatest(a.id, 'x', 0), isFalse);
      expect(s.all().single.freshChapters, 3); // vẫn còn nguyên
    });

    test('mục không có trong kho thì bỏ qua', () async {
      final s = await _store();
      expect(await s.noteLatest(a.id, 'lạ', 10), isFalse);
      expect(s.all(), isEmpty);
    });

    test('mở truyện ra là tắt huy hiệu, không đợi đọc xong', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);
      await s.noteLatest(a.id, 'x', 103);

      await s.markSeen(a.id, 'x');
      expect(s.all().single.freshChapters, 0);
      // Vẫn nhớ đọc tới đâu — "đã thấy" không phải "đã đọc".
      expect(s.all().single.chapterIndex, 10);
    });

    test('đọc tiếp chương mới nhất cũng tắt huy hiệu', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 10, latest: 100);
      await s.noteLatest(a.id, 'x', 103);
      expect(s.all().single.freshChapters, 3);

      await _read(s, a, 'x', chapter: 103, latest: 103);
      expect(s.all().single.freshChapters, 0);
    });
  });

  group('số đếm cho chấm đỏ', () {
    test('đếm số truyện có chương mới, không phải số chương', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 1, latest: 10);
      await _read(s, a, 'y', chapter: 1, latest: 10);
      expect(s.freshCount, 0);

      await s.noteLatest(a.id, 'x', 15); // +5 chương
      await s.noteLatest(a.id, 'y', 11); // +1 chương
      expect(s.freshCount, 2);

      await s.markSeen(a.id, 'x');
      expect(s.freshCount, 1);
    });

    test('kho báo cho người nghe mỗi lần đổi', () async {
      // Thanh điều hướng vẽ lại chấm đỏ nhờ tín hiệu này.
      final s = await _store();
      var beats = 0;
      s.addListener(() => beats++);
      await _read(s, a, 'x', chapter: 1, latest: 10);
      await s.noteLatest(a.id, 'x', 12);
      expect(beats, 2);
    });
  });

  group('chọn mục để đi hỏi', () {
    test('bỏ mục vừa hỏi, giữ mục đã quá hạn', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 1, latest: 10);
      await _read(s, a, 'y', chapter: 1, latest: 10);

      final t0 = DateTime(2026, 1, 1, 12);
      await s.noteLatest(a.id, 'x', 10, now: t0);

      const ttl = Duration(minutes: 30);
      final soon = t0.add(const Duration(minutes: 10));
      expect(s.dueForCheck(ttl: ttl, now: soon).map((r) => r.bookId), ['y']);

      final later = t0.add(const Duration(minutes: 31));
      expect(
        s.dueForCheck(ttl: ttl, now: later).map((r) => r.bookId),
        containsAll(['x', 'y']),
      );
    });

    test('không hỏi quá số mục cho phép mỗi lượt', () async {
      final s = await _store();
      for (var i = 0; i < 5; i++) {
        await _read(s, a, 'b$i', chapter: 1, latest: 10);
      }
      expect(
        s.dueForCheck(ttl: const Duration(minutes: 30), limit: 2).length,
        2,
      );
    });
  });

  group('lượt soát', () {
    test('hỏi từng nguồn rồi báo số truyện vừa ra chương', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 1, latest: 10);
      await _read(s, b, 'y', chapter: 1, latest: 20);

      final asked = <String>[];
      final checker = NewChapterChecker(
        store: s,
        probe: (sourceId, bookId) async {
          asked.add('$sourceId/$bookId');
          return bookId == 'x' ? 12 : 20;
        },
      );

      expect(await checker.run(), 1);
      expect(asked, containsAll(['${a.id}/x', '${b.id}/y']));
      expect(s.all().firstWhere((r) => r.bookId == 'x').freshChapters, 2);
    });

    test('một site chết không làm hỏng cả lượt', () async {
      final s = await _store();
      await _read(s, a, 'chết', chapter: 1, latest: 10);
      await _read(s, a, 'sống', chapter: 1, latest: 10);

      final checker = NewChapterChecker(
        store: s,
        probe: (_, bookId) async {
          if (bookId == 'chết') throw Exception('site sập');
          return 13;
        },
      );

      expect(await checker.run(), 1);
      expect(s.all().firstWhere((r) => r.bookId == 'sống').freshChapters, 3);
    });

    test('site treo không giữ cả lượt soát lại', () async {
      final s = await _store();
      await _read(s, a, 'treo', chapter: 1, latest: 10);

      final checker = NewChapterChecker(
        store: s,
        probe: (_, _) => Future.delayed(const Duration(seconds: 30), () => 99),
        timeout: const Duration(milliseconds: 20),
      );

      expect(await checker.run(), 0);
      expect(s.all().single.freshChapters, 0);
    });

    test('lượt sau trong hạn TTL không hỏi lại', () async {
      final s = await _store();
      await _read(s, a, 'x', chapter: 1, latest: 10);

      var asked = 0;
      final checker = NewChapterChecker(
        store: s,
        probe: (_, _) async {
          asked++;
          return 10;
        },
      );

      await checker.run();
      await checker.run();
      expect(asked, 1);
    });

    test('không hỏi song song quá mức cho phép', () async {
      // Hàng chục site khác nhau, mở tab là bắn hết một lượt — phải có trần.
      final s = await _store();
      for (var i = 0; i < 6; i++) {
        await _read(s, a, 'b$i', chapter: 1, latest: 10);
      }

      var live = 0;
      var peak = 0;
      final checker = NewChapterChecker(
        store: s,
        probe: (_, _) async {
          live++;
          peak = peak > live ? peak : live;
          await Future.delayed(const Duration(milliseconds: 5));
          live--;
          return 10;
        },
        concurrency: 2,
      );

      await checker.run();
      expect(peak, lessThanOrEqualTo(2));
    });

    test('kho rỗng thì không hỏi gì', () async {
      final s = await _store();
      var asked = 0;
      final checker = NewChapterChecker(
        store: s,
        probe: (_, _) async {
          asked++;
          return 1;
        },
      );
      expect(await checker.run(), 0);
      expect(asked, 0);
    });
  });
}
