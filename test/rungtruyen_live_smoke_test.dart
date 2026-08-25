import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/rungtruyen/rungtruyen_backend.dart';
import 'package:metruyen_moi/services/sources/rungtruyen/rungtruyen_site.dart';

/// Live smoke test cho **rungtruyen.com** — cào thật qua mạng để kiểm tra
/// backend đọc đúng HTML thực tế (truyện `/category/{genre}/{story}/`,
/// chương `/chuong-{n}-{slug}/`).
void main() {
  final backend = RungTruyenBackend(site: kRungTruyenSite);

  test('live browse home', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(
      stories.first.id.split('/').length,
      2,
      reason: 'id phải là {genre}/{story}',
    );
    expect(stories.first.poster.url, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live browse genre /category/', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'ngon-tinh',
          name: 'Truyện Ngôn Tình',
          slug: 'ngon-tinh',
        ),
      ),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live categories bóc /category/ nav',
    () async {
      final cats = await backend.fetchCategories();
      expect(cats, isNotEmpty);
      expect(cats.map((c) => c.name), contains('Truyện Ngôn Tình'));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'live detail -> chapters -> content',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      final id = stories.first.id;
      final detail = await backend.fetchStoryDetail(id);
      expect(detail.name, isNotEmpty);
      expect(detail.author, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, greaterThan(0));

      final content = await backend.fetchChapterContent(chapters.last.id);
      expect(content.paragraphs, isNotEmpty);
      expect(content.bookId, detail.id);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
