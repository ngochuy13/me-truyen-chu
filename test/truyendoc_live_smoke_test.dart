import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_backend.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_site.dart';

/// Live smoke test cho **truyendoc.vn** — cào thật qua mạng để kiểm tra backend
/// đọc đúng HTML thực tế (nhất là nội dung chương ngắt dòng bằng `<br>`, không
/// phải `<p>`).
void main() {
  final backend = TruyenDocBackend(site: kTruyenDocSite);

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
      expect(detail.author, isNotEmpty);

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
