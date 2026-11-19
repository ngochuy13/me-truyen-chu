import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/aggregate/multi_source_feed.dart';
import 'package:metruyen_moi/services/aggregate/source_api_pool.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

import 'support/fake_backend.dart';

/// Trang chủ gom hàng chục nguồn: bài này canh **thứ tự xen kẽ**, chuyện nguồn
/// chết không kéo sập cả trang, và con trỏ trang riêng của từng nguồn.
void main() {
  late Prefs prefs;
  late SourceApiPool pool;
  late MeTruyenApi primary;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
    primary = MeTruyenApi(source: fakeSource(id: 'primary'));
    pool = SourceApiPool(prefs: prefs, primary: primary);
    addTearDown(() {
      pool.dispose();
      primary.dispose();
    });
  });

  /// Nguồn trả `<id>-p<page>-<i>` cho mỗi trang, [pages] trang rồi hết.
  NovelSource pager(String id, {int pages = 1, int perPage = 3}) => fakeSource(
    id: id,
    build: () => FakeBackend(
      onStories: (filter, page) async => page > pages
          ? const []
          : [
              for (var i = 0; i < perPage; i++)
                fakeStory('$id-p$page-$i', author: '$id-$page-$i'),
            ],
    ),
  );

  MultiSourceFeed feedOver(
    List<NovelSource> sources, {
    SourcePageLoader? load,
    bool sortByDate = false,
  }) => MultiSourceFeed(
    pool: pool,
    sources: sources,
    sortByDate: sortByDate,
    load:
        load ??
        (api, page) =>
            api.fetchStories(filter: const StoryFilter(), page: page),
  );

  test(
    'trộn xen kẽ vòng tròn, không phải hết nguồn này mới tới nguồn kia',
    () async {
      final feed = feedOver([pager('a'), pager('b'), pager('c')]);

      final batch = await feed.nextBatch();

      expect(batch.map((s) => s.sourceId).take(6), [
        'a',
        'b',
        'c',
        'a',
        'b',
        'c',
      ]);
    },
  );

  test(
    'một nguồn chết không làm hỏng lượt gom, và được đếm vào scope',
    () async {
      final broken = fakeSource(
        id: 'dead',
        build: () => FakeBackend(
          onStories: (_, _) async =>
              throw const ApiException('Không kết nối được máy chủ.'),
        ),
      );
      final feed = feedOver([pager('a'), broken, pager('b')]);

      final batch = await feed.nextBatch();

      expect(batch, isNotEmpty);
      expect(batch.every((s) => s.sourceId != 'dead'), isTrue);
      expect(feed.scope.total, 3);
      expect(feed.scope.failed, 1);
      expect(feed.scope.live, 2);
      expect(feed.scope.degraded, isTrue);
    },
  );

  test(
    'loader trả null = nguồn không phục vụ bộ lọc -> bỏ, không tính là lỗi',
    () async {
      final feed = feedOver(
        [pager('a'), pager('b')],
        load: (api, page) async {
          if (api.source.id == 'b') return null;
          return api.fetchStories(filter: const StoryFilter(), page: page);
        },
      );

      final batch = await feed.nextBatch();

      expect(batch.every((s) => s.sourceId == 'a'), isTrue);
      expect(feed.scope.failed, 0, reason: 'không hiểu bộ lọc khác với hỏng');
    },
  );

  test(
    'mỗi nguồn giữ con trỏ trang riêng, cạn đệm mới gọi trang sau',
    () async {
      final feed = feedOver([pager('a', pages: 2, perPage: 2)]);

      final first = await feed.nextBatch();
      final second = await feed.nextBatch();

      expect(first.map((s) => s.name), ['a-p1-0', 'a-p1-1']);
      expect(second.map((s) => s.name), ['a-p2-0', 'a-p2-1']);
      expect(await feed.nextBatch(), isEmpty);
      expect(feed.exhausted, isTrue);
    },
  );

  test('reset cho nguồn từng lỗi một cơ hội nữa', () async {
    var attempt = 0;
    final flaky = fakeSource(
      id: 'flaky',
      build: () => FakeBackend(
        onStories: (_, _) async {
          attempt++;
          if (attempt == 1) throw const ApiException('lỗi mạng');
          return [fakeStory('về rồi')];
        },
      ),
    );
    final feed = feedOver([flaky]);

    await feed.nextBatch();
    expect(feed.scope.failed, 1);

    feed.reset();
    final after = await feed.nextBatch();

    expect(after.map((s) => s.name), ['về rồi']);
    expect(feed.scope.failed, 0);
  });

  test('bản trùng giữa các nguồn gộp thành một thẻ mang đủ nguồn', () async {
    NovelSource sameCatalog(String id) => fakeSource(
      id: id,
      build: () => FakeBackend(
        onStories: (_, page) async =>
            page > 1 ? const [] : [fakeStory('Đấu Phá Thương Khung')],
      ),
    );
    final feed = feedOver([
      sameCatalog('a'),
      sameCatalog('b'),
      sameCatalog('c'),
    ]);

    final batch = await feed.nextBatch();

    expect(batch, hasLength(1));
    expect(batch.single.sourceCount, 3);
  });

  test('không chờ hết mọi nguồn mới trả hàng cho màn đầu', () async {
    // 12 nguồn, mỗi nguồn 20 truyện: một đợt 6 nguồn đã quá đủ kín màn, nên
    // 6 nguồn còn lại không được phép giữ chân lượt đầu.
    var touched = 0;
    NovelSource counted(String id) => fakeSource(
      id: id,
      build: () => FakeBackend(
        onStories: (_, page) async {
          touched++;
          return page > 1
              ? const []
              : [for (var i = 0; i < 20; i++) fakeStory('$id-$i')];
        },
      ),
    );
    final feed = feedOver([for (var i = 0; i < 12; i++) counted('s$i')]);

    await feed.nextBatch();

    expect(touched, lessThan(12), reason: 'nguồn chậm không giữ chân màn đầu');
  });

  test('truyện đã hiện từ cache không bị đổ lại ở lượt sau', () async {
    NovelSource fixed(String id) => fakeSource(
      id: id,
      build: () => FakeBackend(
        onStories: (_, page) async => page > 1
            ? const []
            : [fakeStory('Tru Tiên'), fakeStory('Thánh Khư')],
      ),
    );
    final feed = feedOver([fixed('a')]);

    // Giả lập: trang chủ vừa dựng lại "Tru Tiên" từ cache đĩa.
    feed.skip([fakeStory('Tru Tiên').withOrigin('a')]);
    final batch = await feed.nextBatch();

    expect(batch.map((s) => s.name), ['Thánh Khư']);
  });

  group('sắp theo ngày cập nhật', () {
    /// Nguồn trả truyện kèm ngày ra chương (hoặc `null` để giả nguồn không có).
    NovelSource dated(String id, List<(String, DateTime?)> rows) => fakeSource(
      id: id,
      build: () => FakeBackend(
        onStories: (_, page) async => page > 1
            ? const []
            : [
                for (final (name, at) in rows)
                  Story(
                    id: '$id-$name',
                    name: name,
                    slug: '',
                    synopsis: '',
                    author: 'A',
                    statusName: '',
                    latestIndex: 1,
                    poster: const Poster(),
                    newChapAt: at,
                  ),
              ],
      ),
    );

    DateTime day(int d) => DateTime(2026, 9, d);

    test('mới nhất lên đầu, bất kể nguồn nào trả về trước', () async {
      final feed = feedOver([
        dated('a', [('a-cũ', day(1)), ('a-mới', day(9))]),
        dated('b', [('b-giữa', day(5)), ('b-cũ-nhất', day(2))]),
      ], sortByDate: true);

      final batch = await feed.nextBatch();

      expect(batch.map((s) => s.name), [
        'a-mới', // 9/9
        'b-giữa', // 5/9
        'b-cũ-nhất', // 2/9
        'a-cũ', // 1/9
      ]);
    });

    test(
      'truyện KHÔNG có ngày giữ nguyên chỗ, không bị đẩy xuống đáy',
      () async {
        // Nguồn 'b' không trả ngày bao giờ — sắp kiểu "không ngày xuống cuối" là
        // nó biến mất khỏi trang chủ.
        final feed = feedOver([
          dated('a', [('a-cũ', day(1)), ('a-mới', day(9))]),
          dated('b', [('b-1', null), ('b-2', null)]),
        ], sortByDate: true);

        final batch = await feed.nextBatch();

        expect(batch.map((s) => s.name), ['a-mới', 'b-1', 'a-cũ', 'b-2']);
      },
    );

    test('tắt cờ thì giữ nguyên thứ tự xen kẽ vòng tròn', () async {
      final feed = feedOver([
        dated('a', [('a-cũ', day(1)), ('a-mới', day(9))]),
        dated('b', [('b-giữa', day(5)), ('b-cũ-nhất', day(2))]),
      ]);

      final batch = await feed.nextBatch();

      expect(batch.map((s) => s.name), [
        'a-cũ',
        'b-giữa',
        'a-mới',
        'b-cũ-nhất',
      ]);
    });
  });

  test('mọi truyện đều gắn nguồn nó đến từ', () async {
    final feed = feedOver([pager('a'), pager('b')]);

    final batch = await feed.nextBatch();

    expect(batch.every((s) => s.sourceId.isNotEmpty), isTrue);
  });
}
