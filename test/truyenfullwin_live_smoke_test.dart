import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_site.dart';

/// Live smoke test cho **truyenfull.win** — cào thật qua mạng để kiểm tra
/// backend (dùng chung engine truyenfull) đọc đúng HTML thực tế.
void main() {
  final backend = TruyenFullBackend(site: kTruyenFullWinSite);

  test('live browse', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.id, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live detail -> chapters -> content',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      final id = stories.first.id;
      final detail = await backend.fetchStoryDetail(id);
      expect(detail.name, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, greaterThan(0));

      final content = await backend.fetchChapterContent(chapters.first.id);
      expect(content.paragraphs, isNotEmpty);
      expect(content.bookId, detail.id);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
