import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/madara/madara_backend.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Live smoke test cho **truyenhaynhat.com** — cào thật qua mạng để kiểm tra
/// engine Madara đọc đúng HTML thực tế (đường `/theloai/` + `/tacgia/`).
void main() {
  final backend = _Backend(site: kTruyenHayNhatSite);

  test('live browse home', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.poster.url, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live browse genre /theloai/', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'hien-dai', name: 'Hiện Đại', slug: 'hien-dai'),
      ),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live categories bóc /theloai/ (không gạch nối)',
    () async {
      final cats = await backend.fetchCategories();
      expect(cats, isNotEmpty);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'live detail -> ajax chapters -> content',
    () async {
      final detail = await backend.fetchStoryDetail('yeu-anh-lang-tham');
      expect(detail.name, isNotEmpty);
      expect(detail.genres, isNotEmpty);
      expect(detail.author, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, 1);

      final content = await backend.fetchChapterContent(chapters.first.id);
      expect(content.paragraphs, isNotEmpty);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}

/// Backend riêng để test — đè logName như source.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'TruyenHayNhat';
}
