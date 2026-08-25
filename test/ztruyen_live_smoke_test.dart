import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/ztruyen/ztruyen_backend.dart';
import 'package:metruyen_moi/services/sources/ztruyen/ztruyen_site.dart';

/// Live smoke — cần mạng; chạy riêng khi sửa source.
void main() {
  final backend = ZtruyenBackend(site: kZtruyenSite);

  test('live browse home', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.poster.url, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live browse genre', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'co-dai', name: 'Cổ Đại', slug: 'co-dai'),
      ),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live categories', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.any((c) => c.name == 'Cổ Đại'), isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live detail -> chapters -> content',
    () async {
      final detail = await backend.fetchStoryDetail('yeu-em-nhieu-den-the');
      expect(detail.name, isNotEmpty);
      expect(detail.genres, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, 1);

      final content = await backend.fetchChapterContent(chapters.first.id);
      expect(content.paragraphs, isNotEmpty);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test('live search', () async {
    final results = await backend.searchStories('vong uu co');
    expect(results, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
