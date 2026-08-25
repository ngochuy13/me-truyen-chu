import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenchutop/truyenchutop_backend.dart';
import 'package:metruyen_moi/services/sources/truyenchutop/truyenchutop_site.dart';

/// Live smoke test cho **truyenchu.top** — cào thật qua mạng để kiểm tra backend
/// đọc đúng HTML thực tế (bìa proxy hsingh.app, chương ngắt dòng `<br>`, danh
/// sách chương phân trang AJAX `tw_ajax`).
void main() {
  final backend = TruyenChuTopBackend(site: kTruyenChuTopSite);

  test('live browse', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.id, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'live detail -> chapters (AJAX) -> content',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      final id = stories.first.id;
      final detail = await backend.fetchStoryDetail(id);
      expect(detail.name, isNotEmpty);
      expect(detail.author, isNotEmpty);

      final chapters = await backend.fetchChapters(detail.id);
      expect(chapters, isNotEmpty);
      expect(chapters.first.index, greaterThan(0));

      // Truyện >50 chương -> trang 2 phải đi qua AJAX admin-ajax.
      if (detail.chapterCount > 50) {
        final page2 = await backend.fetchChapters(detail.id, page: 2);
        expect(page2, isNotEmpty);
        expect(page2.first.index, greaterThan(50));
      }

      final content = await backend.fetchChapterContent(chapters.first.id);
      expect(content.paragraphs, isNotEmpty);
      expect(content.bookId, detail.id);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
