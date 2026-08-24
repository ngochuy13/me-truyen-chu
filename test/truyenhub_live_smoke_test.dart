import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenhub/truyenhub_backend.dart';
import 'package:metruyen_moi/services/sources/truyenhub/truyenhub_site.dart';

/// Live smoke test cho **TruyenHub** (`truyenhub.net`). Cần mạng thật — chạy
/// riêng / bỏ qua khi CI không có mạng.
void main() {
  test('smoke: browse -> detail -> chapters -> content', () async {
    final backend = TruyenHubBackend(site: kTruyenHubSite);
    addTearDown(backend.dispose);

    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty, reason: 'trang chủ phải có truyện');

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.name, isNotEmpty);

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty, reason: 'trang chi tiết phải có chương');

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.paragraphs, isNotEmpty, reason: 'chương phải có nội dung');
  });
}
