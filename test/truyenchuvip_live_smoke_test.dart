import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenchuvip/truyenchuvip_backend.dart';
import 'package:metruyen_moi/services/sources/truyenchuvip/truyenchuvip_site.dart';

/// Live smoke test cho **truyenchuvip.com** — cào thật qua mạng để kiểm tra
/// backend đọc đúng HTML thực tế (truyện `/{slug}/`, chương `/{slug}-{n}/`).
void main() {
  final backend = TruyenChuVipBackend(site: kTruyenChuVipSite);

  test('live browse home', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.poster.url, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live browse genre /category/', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'ngon-tinh-do-thi',
          name: 'Đô Thị',
          slug: 'ngon-tinh-do-thi',
        ),
      ),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live categories bóc /category/ (không nhóm quản trị)',
    () async {
      final cats = await backend.fetchCategories();
      expect(cats, isNotEmpty);
      expect(cats.any((c) => c.id.startsWith('test')), isFalse);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'live detail -> chapters -> content',
    () async {
      final detail = await backend.fetchStoryDetail('dao-tinh');
      expect(detail.name, isNotEmpty);
      expect(detail.author, isNotEmpty);
      expect(detail.genres, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, greaterThan(0));

      final content = await backend.fetchChapterContent(chapters.last.id);
      expect(content.paragraphs, isNotEmpty);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
