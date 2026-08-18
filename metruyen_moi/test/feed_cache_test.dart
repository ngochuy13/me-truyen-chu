import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/feed_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
    SharedPreferences.setMockInitialValues({
      'feed_v1_src-bad_all|all|latest|': 'không phải json',
    });
    final got = await FeedCache.instance.read('src-bad', const StoryFilter());
    expect(got, isNull);
  });
}
