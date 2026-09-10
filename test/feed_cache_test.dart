import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/feed_cache.dart';

Story _story(String id, {String? name}) => Story(
  id: id,
  name: name ?? 'Truyện $id',
  slug: 'truyen-$id',
  synopsis: 'Tóm tắt',
  author: 'Tác giả',
  statusName: 'Đang cập nhật',
  latestIndex: 3,
  poster: Poster(url: 'https://cdn/cover-$id.jpg'),
  newChapAt: DateTime(2026, 1, 1),
  viewCount: 100,
  reviewScore: 4.5,
  chapterCount: 10,
);

void main() {
  late Directory tmp;

  setUp(() {
    // Mỗi test một thư mục tạm sạch — không đụng cache thật trên máy.
    tmp = Directory.systemTemp.createTempSync('feed_cache_test');
    FeedCache.useDirectory(tmp);
  });

  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('write rồi read lại trả đúng danh sách (round-trip)', () async {
    final cache = FeedCache.instance;
    const filter = StoryFilter();
    await cache.write(
      'src-a',
      filter,
      [_story('1'), _story('2', name: 'Truyện B')],
      const [Category(id: '1', name: 'Tiên hiệp', slug: 'tien-hiep')],
    );

    final got = await cache.read('src-a', filter);
    expect(got, isNotNull);
    expect(got!.stories, hasLength(2));
    expect(got.stories[0].id, '1');
    expect(got.stories[1].name, 'Truyện B');
    expect(got.categories.single.id, '1');
    expect(got.stories[0].poster.url, 'https://cdn/cover-1.jpg');
    expect(got.stories[0].newChapAt, DateTime(2026, 1, 1));
  });

  test('nguồn gốc + các nguồn trùng sống sót qua cache', () async {
    // Mở lại app mà mất nguồn gốc thì mọi thẻ mở nhầm sang nguồn đang đăng
    // nhập, và huy hiệu "N nguồn" biến mất.
    final merged = _story('1').withOrigin(
      'nguon-a',
      mirrors: [_story('9').withOrigin('nguon-b')],
    );

    await FeedCache.instance.write('all-2-x', const StoryFilter(), [
      merged,
    ], const []);
    final back = await FeedCache.instance.read('all-2-x', const StoryFilter());

    expect(back, isNotNull);
    final story = back!.stories.single;
    expect(story.sourceId, 'nguon-a');
    expect(story.sourceCount, 2);
    expect(story.mirrors.single.sourceId, 'nguon-b');
    expect(story.mirrors.single.id, '9');
  });

  test('bộ lọc khác nhau -> cache riêng không đụng nhau', () async {
    final cache = FeedCache.instance;
    final a = StoryFilter(status: StatusFilter.completed);
    final b = StoryFilter(status: StatusFilter.updating);

    await cache.write('src-a', a, [_story('1')], const []);
    await cache.write('src-a', b, [_story('2')], const []);

    final gotB = await cache.read('src-a', b);
    expect(gotB!.stories.single.id, '2');

    final gotA = await cache.read('src-a', a);
    expect(gotA!.stories.single.id, '1');
  });

  test('nguồn khác nhau -> cache riêng', () async {
    final cache = FeedCache.instance;
    const filter = StoryFilter();

    await cache.write('src-a', filter, [_story('1')], const []);
    await cache.write('src-b', filter, [_story('2')], const []);

    expect((await cache.read('src-a', filter))!.stories.single.id, '1');
    expect((await cache.read('src-b', filter))!.stories.single.id, '2');
  });

  test('chưa ghi thì read trả null', () async {
    final got = await FeedCache.instance.read('src-x', const StoryFilter());
    expect(got, isNull);
  });

  test('dữ liệu hỏng -> trả null thay vì crash', () async {
    // Ghi trực tiếp một file "không phải JSON" đúng khoá cache.
    final file = File(
      '${tmp.path}${Platform.pathSeparator}'
      '${FeedCache.fileNameFor('src-bad', const StoryFilter())}',
    );
    file.writeAsStringSync('không phải json');
    final got = await FeedCache.instance.read('src-bad', const StoryFilter());
    expect(got, isNull);
  });

  // Khoá cache trở thành **tên file**: một ký tự Windows cấm là mọi lần ghi
  // ném lỗi, bị catch nuốt, cache chết lặng lẽ trên desktop.
  group('tên file cache hợp lệ trên mọi nền tảng', () {
    test('không chứa ký tự cấm của Windows', () {
      final name = FeedCache.fileNameFor(
        'src-a',
        const StoryFilter(
          category: Category(id: 'a/b', name: 'X', slug: 'x'),
        ),
      );
      for (final c in r'|\/:*?"<>'.split('')) {
        expect(name.contains(c), isFalse, reason: 'còn ký tự "$c" trong $name');
      }
    });

    test('hai bộ lọc khác nhau vẫn ra hai tên khác nhau', () {
      expect(
        FeedCache.fileNameFor('s', StoryFilter(status: StatusFilter.completed)),
        isNot(
          FeedCache.fileNameFor(
            's',
            StoryFilter(status: StatusFilter.updating),
          ),
        ),
      );
    });

    test('ghi được thật ra đĩa (không bị catch nuốt lỗi)', () async {
      const filter = StoryFilter();
      await FeedCache.instance.write('src-a', filter, [_story('1')], const []);
      expect(
        tmp.listSync().whereType<File>().length,
        1,
        reason: 'write() nuốt lỗi, nên phải soi đĩa mới biết nó có ghi không',
      );
    });
  });
}
