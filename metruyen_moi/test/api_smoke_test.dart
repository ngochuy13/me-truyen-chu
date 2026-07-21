import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';

/// Smoke test chạm cả HAI backend thật qua facade — xác minh browse + giải mã
/// chương sau khi tách nguồn. Cần mạng.
void main() {
  for (final backend in Backend.values) {
    group('[${backend.label}]', () {
      final api = MeTruyenApi(backend: backend);

      test('browse -> detail -> chapters -> content', () async {
        final stories = await api.fetchStories(filter: const StoryFilter());
        expect(stories, isNotEmpty, reason: 'danh sách truyện rỗng');
        final s = stories.first;
        // ignore: avoid_print
        print('[${backend.label}] BOOK: ${s.name} | id=${s.id} | ${s.latestIndex} ch');

        final detail = await api.fetchStoryDetail(s.id);
        expect(detail.id, s.id);

        final chapters = await api.fetchChapters(s.id);
        expect(chapters, isNotEmpty, reason: 'danh sách chương rỗng');

        final content = await api.fetchChapterContent(chapters.first.id);
        expect(content.paragraphs, isNotEmpty, reason: 'nội dung rỗng');
        // ignore: avoid_print
        print('[${backend.label}] CH: ${content.name} | ${content.paragraphs.length} đoạn'
            ' | next=${content.nextId ?? "-"} | "${content.paragraphs.first.substring(0, content.paragraphs.first.length.clamp(0, 40))}"');
      });

      test('search + categories', () async {
        final cats = await api.fetchCategories();
        expect(cats, isNotEmpty, reason: 'thể loại rỗng');
        final kw = backend == Backend.metruyenchu ? 'tu tien' : 'the';
        final found = await api.searchStories(kw);
        // ignore: avoid_print
        print('[${backend.label}] search "$kw"=${found.length} categories=${cats.length}');
      });

      tearDownAll(api.dispose);
    });
  }
}
