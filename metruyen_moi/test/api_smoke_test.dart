import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';

/// Smoke test chạm backend thật `metruyenchu.co` — xác minh lớp API + giải mã
/// chương sau khi migrate. Cần mạng. Chạy: `flutter test test/api_smoke_test.dart`.
void main() {
  final api = MeTruyenApi();

  test('browse -> detail -> chapters -> decrypt content', () async {
    final stories = await api.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty, reason: 'danh sách truyện rỗng');
    final s = stories.first;
    // ignore: avoid_print
    print('BOOK: ${s.name} | id=${s.id} | ${s.latestIndex} chương | ${s.viewCount} view');

    final detail = await api.fetchStoryDetail(s.id);
    expect(detail.id, s.id);

    final chapters = await api.fetchChapters(s.id);
    expect(chapters, isNotEmpty, reason: 'danh sách chương rỗng');

    final nav = await api.fetchChapterSelectList(s.id);
    expect(nav, isNotEmpty, reason: 'select-list rỗng');

    final content = await api.fetchChapterContent(chapters.first.id);
    expect(content.paragraphs, isNotEmpty, reason: 'giải mã ra rỗng');
    // ignore: avoid_print
    print('CHAPTER: ${content.name} | ${content.paragraphs.length} đoạn');
    // ignore: avoid_print
    print('  → "${content.paragraphs.first}"');
    // Nội dung thật là tiếng Việt có dấu -> phải chứa ký tự ngoài ASCII.
    expect(content.paragraphs.join().runes.any((r) => r > 127), isTrue,
        reason: 'nội dung không phải tiếng Việt (giải mã sai?)');
  });

  test('search / ranking / categories', () async {
    final found = await api.searchStories('tu tien');
    expect(found, isNotEmpty, reason: 'tìm kiếm rỗng');

    final ranking = await api.fetchRanking(type: LeaderboardType.overall);
    expect(ranking, isNotEmpty, reason: 'bảng xếp hạng rỗng');

    final cats = await api.fetchCategories();
    expect(cats, isNotEmpty, reason: 'thể loại rỗng');
    // ignore: avoid_print
    print('search=${found.length} ranking=${ranking.length} categories=${cats.length}');
  });

  tearDownAll(api.dispose);
}
