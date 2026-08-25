import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenhot/truyenhot_backend.dart';
import 'package:metruyen_moi/services/sources/truyenhot/truyenhot_site.dart';

/// Endpoint test cho nguồn **truyenhot.net** — MockClient trả HTML giống đúng
/// markup SSR đã probe:
/// - Danh sách: `<a href="/truyen/{slug}" class="sl-card" id="sl-{id}">`
///   + `.sl-title` (tên) + `.sl-meta` (tác giả · số chương) + `.sl-tag-full` (Full).
/// - Detail: `<h1 itemprop="name">` + liên kết tác giả `itemprop="author"` + thể
///   loại `rel="tag"` + `#storyDescription`.
/// - Chương: danh sách `<a href=".../chuong-{n}">`; trang chương nhúng `const url`
///   trỏ file tĩnh CDN; file trả đoạn văn thuần.
/// - Search: `/search?q=` trả JSON.
void main() {
  late TruyenHotBackend backend;
  final calls = <http.Request>[];

  const cover = 'https://cdn.example/covers/abc.jpg';
  const listPage = '''
<div>
<a href="/truyen/ta-dua-tien-quan-di-ngoi-tu" class="sl-card" id="sl-47873">
<div class="sl-body">
<h3 class="sl-title">Ta Đưa Tiên Quân Đi Ngồi Tù</h3>
<div class="sl-meta">
<span><i class="bi bi-pen me-1"></i>Xuyên Thượng Vũ</span>
<span><i class="bi bi-book me-1"></i>85</span>
<span><i class="bi bi-eye me-1"></i>97</span>
</div>
<div class="sl-tags">
<span class="sl-tag">Ngôn Tình</span>
<span class="sl-tag sl-tag-full">Full</span>
</div>
</div>
</a>
</div>
<a href="/the-loai/ngon-tinh">Ngôn Tình</a>
<a href="/the-loai/kiem-hiep">Kiếm Hiệp</a>
''';

  const detailPage =
      '''
<html><head><title>Ta Đưa Tiên Quân Đi Ngồi Tù | TruyenHot</title></head>
<body>
<a href="/truyen/ta-dua-tien-quan-di-ngoi-tu/chuong-1">Chương 1</a>
<a href="/truyen/ta-dua-tien-quan-di-ngoi-tu/chuong-85">Chương 85</a>
<h1 itemprop="name" class="story-title">Ta Đưa Tiên Quân Đi Ngồi Tù</h1>
<div class="story-meta-grid-v2">
<div><span class="meta-label-v2">Tác giả:</span>
<a class="meta-val-link" href="/tac-gia/xuyen-thuong-vu" itemprop="author">Xuyên Thượng Vũ</a></div>
<div><span class="meta-label-v2">Trạng thái:</span>
<span class="badge bg-success-gradient">Hoàn thành</span></div>
</div>
<div class="story-header-categories">
<a href="/the-loai/ngon-tinh" rel="tag">Ngôn Tình</a>
<a href="/the-loai/huyen-huyen" rel="tag">Huyền Huyễn</a>
</div>
<div id="storyDescription" itemprop="description">Đoạn mở đầu.<br/>Đoạn kế tiếp.</div>
<div src="$cover"></div>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Ta Đưa Tiên Quân Đi Ngồi Tù - Chương 1 | TruyenHot</title></head>
<body>
<div id="chapterText" style="white-space: pre-line;">Đoạn một nội dung chương truyện.
Đoạn hai nội dung chương truyện.</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenHotBackend(
      site: kTruyenHotSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path == '/search') {
          const body =
              '[{"id":2679,"title":"Kiếm Động Cửu Thiên","slug":"kiem-dong-cuu-thien","total_chapters":1149,"total_views":1943,"author_name":"Cô Đơn Địa Phi"}]';
          return http.Response.bytes(
            utf8.encode(body),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/truyen-moi' || path == '/') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/the-loai/kiem-hiep') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path.startsWith('/truyen/ta-dua-tien-quan-di-ngoi-tu/chuong-')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path == '/truyen/ta-dua-tien-quan-di-ngoi-tu') {
          return http.Response(detailPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('browse -> detail -> chapters -> content', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'ta-dua-tien-quan-di-ngoi-tu');
    expect(stories.first.name, 'Ta Đưa Tiên Quân Đi Ngồi Tù');
    expect(stories.first.statusName, 'Hoàn thành');
    expect(stories.first.chapterCount, 85);

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.author, 'Xuyên Thượng Vũ');
    expect(detail.genres, contains('Ngôn Tình'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 85, reason: 'danh sách chương sắp giảm dần');
    expect(chapters.last.id, 'ta-dua-tien-quan-di-ngoi-tu/chuong-1');

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, 'Đoạn một nội dung chương truyện.');
  });

  test('search + categories', () async {
    final found = await backend.searchStories('kiem');
    expect(found, isNotEmpty);

    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Ngôn Tình'));
  });
}
