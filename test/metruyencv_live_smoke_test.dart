import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// Live smoke test cho **MeTruyenCV** (`ios.lonoapp.net`) — cào thật qua mạng.
///
/// Website marketing `metruyencv.com` đã đóng cửa ("Tạm biệt") nhưng backend
/// API app dùng vẫn sống — đây là nguồn bảo vệ app không bị cắt khi kho
/// chính gặp sự cố. Xem doc/sources/CHANGELOG.md 2026-09-04 (lượt 6).
void main() {
  final backend = MetruyenCvBackend();

  test('live browse books', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.name, isNotEmpty);
    expect(stories.first.id, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('live detail -> chapters -> content', () async {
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
  }, timeout: const Timeout(Duration(seconds: 45)));
}
