import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/metruyen/metruyen_backend.dart';
import 'package:metruyen_moi/services/sources/metruyen/metruyen_site.dart';

/// Endpoint test cho nguồn **MeTruyen** (`metruyen.org`) — MockClient trả HTML
/// theo khuôn `init-manga` đã khảo sát live:
/// - Danh sách `/truyen/`: card `div.uk-panel` (ảnh bìa `img.image-3-4`, tên
///   `h3.uk-h5 > a`, nút tới chương mới nhất).
/// - Chi tiết: `h1`, meta `Tác giả:` / `Tình trạng:`, tóm tắt `#tab-overview`,
///   mục lục `.chapter-item` phân trang `/chuong/page/{n}/`.
/// - Nội dung chương: `div#chapter-content > p`.
void main() {
  late MetruyenBackend backend;
  final calls = <http.Request>[];

  const cover =
      'https://metruyen.org/wp-content/uploads/2026/07/Ban-gai-toi-dang-yeu-nhat-tren-doi.jpg';

  const listPage =
      '''
<div class="uk-grid-small">
<div>
<div class="uk-panel uk-position-relative">
<div class="uk-overflow-hidden">
<a href="https://metruyen.org/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi/">
<img class="image-3-4" src="$cover" alt="Bạn gái tôi đáng yêu nhất trên đời">
</a>
</div>
<h3 class="uk-h5">
<a class="uk-link-heading" href="https://metruyen.org/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi/">
Bạn gái tôi đáng yêu nhất trên đời</a>
</h3>
<p>
<a class="uk-button" href="https://metruyen.org/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi/chuong-53/">Chương 53</a>
</p>
</div>
</div>
<div>
<div class="uk-panel uk-position-relative">
<div class="uk-overflow-hidden">
<a href="https://metruyen.org/truyen/cap-doi-ac-quy/">
<img class="image-3-4" src="$cover" alt="Cặp đôi ác quỷ">
</a>
</div>
<h3 class="uk-h5">
<a class="uk-link-heading" href="https://metruyen.org/truyen/cap-doi-ac-quy/">Cặp đôi ác quỷ</a>
</h3>
<p>
<a class="uk-button" href="https://metruyen.org/truyen/cap-doi-ac-quy/chuong-12/">Chương 12</a>
</p>
</div>
</div>
</div>
''';

  const detailPage = '''
<html><head><title>Bạn gái tôi đáng yêu nhất trên đời</title></head>
<body>
<h1>Bạn gái tôi đáng yêu nhất trên đời</h1>
<div class="manga-block">
<p>Tác giả: Xa Li Tửu Nguồn: Tấn Giang Tình trạng: Hoàn thành Editor: Hạ An Thể loại: Ngôn tình</p>
</div>
<div id="tab-overview">
<p>Giới thiệu: Ngày nọ, mấy người bạn cùng phòng thảo luận về người con gái đáng yêu nhất.</p>
</div>
<div class="uk-switcher">
<div class="chapter-list">
<div class="chapter-item">
<a class="uk-link-toggle" href="https://metruyen.org/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi/chuong-1/">
<h3 class="uk-link-heading">Chương 1</h3>
</a>
</div>
<div class="chapter-item">
<a class="uk-link-toggle" href="https://metruyen.org/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi/chuong-2/">
<h3 class="uk-link-heading">Chương 2</h3>
</a>
</div>
</div>
</div>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Chương 1</title></head>
<body>
<div id="chapter-content" class="uk-article text-based">
<p data-p-id="x">Giữa mùa hè, mặt trời treo cao. Hai bên con đường trong trường đại học cây cối rậm rạp.</p>
<p>Ngẫu nhiên có ngọn gió thổi qua như một đợt nắng nóng thổi vào người.</p>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = MetruyenBackend(
      site: kMetruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path.endsWith('chuong-1')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path.startsWith('/truyen/ban-gai-toi-dang-yeu-nhat-tren-doi')) {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/truyen' || path == '/truyen/') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('metruyen'));
  });

  test('browse /truyen/ reads story cards (id = slug)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'ban-gai-toi-dang-yeu-nhat-tren-doi');
    expect(stories.first.name, 'Bạn gái tôi đáng yêu nhất trên đời');
    expect(stories.first.poster.url, isNotEmpty);
  });

  test(
    'browse page 1 lists all cards, beyond is empty (no story paging)',
    () async {
      final page1 = await backend.fetchStories(
        filter: const StoryFilter(sort: SortOption.latest),
      );
      expect(page1.length, 2);

      final page2 = await backend.fetchStories(
        filter: const StoryFilter(sort: SortOption.latest),
        page: 2,
      );
      expect(page2, isEmpty);
    },
  );

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail(
      'ban-gai-toi-dang-yeu-nhat-tren-doi',
    );
    expect(detail.name, contains('Bạn gái tôi'));
    expect(detail.author, 'Xa Li Tửu');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.synopsis, contains('Ngày nọ'));

    final chapters = await backend.fetchChapters(detail.id, page: 1);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 2);
    expect(chapters.first.id, 'ban-gai-toi-dang-yeu-nhat-tren-doi/chuong-2');

    final content = await backend.fetchChapterContent(
      'ban-gai-toi-dang-yeu-nhat-tren-doi/chuong-1',
    );
    expect(content.bookId, 'ban-gai-toi-dang-yeu-nhat-tren-doi');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Giữa mùa hè'));
  });
}
