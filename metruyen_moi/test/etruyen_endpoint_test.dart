import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/etruyen/etruyen_backend.dart';
import 'package:metruyen_moi/services/sources/etruyen/etruyen_site.dart';

/// Endpoint test cho nguồn **etruyen.online** — MockClient trả HTML giống
/// đúng markup SSR đã probe (Vue SSR):
/// - Danh sách: `<a href="/truyen/{slug}" class="d-block text-decoration-none">`
///   + `<h3 class="story-item__name">` (tên) + ảnh bìa + huy hiệu `Hoàn`.
/// - Detail: JSON-LD `Book` (tên/tác giả/mô tả/bìa) + thể loại `/the-loai/{}`
///   + các `<link rel="prefetch"> ../chuong-{n}`.
/// - Chương: `<div class="content-chapter">` chứa nhiều `<p>`.
void main() {
  late EtruyenBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div>
<a href="https://etruyen.online/truyen/an-tinh-chon-man-loan" class="d-block text-decoration-none">
<div class="story-item__image">
<img src="https://trquyen.8cache.com/images/story/2026/07/an-tinh-chon-man-loan.jpg" alt="..." class="img-fluid">
</div>
<h3 class="story-item__name text-one-row story-name ">Ân Tình Chốn Màn Loan</h3>
<div class="list-badge">
<span class="story-item__badge badge text-bg-primary me-1">Hoàn</span>
</div>
</a>
</div>
<div>
<a href="https://etruyen.online/the-loai/tien-hiep">Tiên Hiệp</a>
<a href="https://etruyen.online/the-loai/ngon-tinh">Ngôn Tình</a>
</div>
''';

  const detailPage = '''
<html><head>
<link rel="prefetch" href="https://etruyen.online/truyen/an-tinh-chon-man-loan/chuong-1">
<link rel="prefetch" href="https://etruyen.online/truyen/an-tinh-chon-man-loan/chuong-2">
<script type="application/ld+json">
{"@context":"https://schema.org/","@type":"Book","name":"Ân Tình Chốn Màn Loan",
"author":{"@type":"Person","name":"Quế Hoa Thiêm Kính"},
"image":"https://trquyen.8cache.com/images/story/2026/07/an-tinh-chon-man-loan.webp",
"description":"Đọc Truyện Ân Tình Chốn Màn Loan của tác giả Quế Hoa Thiêm Kính, cập nhật chương mới đầy đủ trên web etruyen.online."}
</script>
</head><body><h1>Ân Tình Chốn Màn Loan</h1>
<a href="https://etruyen.online/the-loai/ngon-tinh">Ngôn Tình</a>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Ân Tình Chốn Màn Loan - Chương 1 | Etruyen</title></head>
<body>
<div class="content-chapter">
<article>
<p>Đoạn một của chương truyện.</p>
<p>Đoạn hai của chương truyện.</p>
</article>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = EtruyenBackend(
      site: kEtruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path == '/danh-sach/hot' || path == '/tim-kiem') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/the-loai/ngon-tinh') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path.startsWith('/truyen/an-tinh-chon-man-loan/chuong-')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path == '/truyen/an-tinh-chon-man-loan') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('browse -> detail -> chapters -> content', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.mostRead),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'an-tinh-chon-man-loan');
    expect(stories.first.name, 'Ân Tình Chốn Màn Loan');
    expect(stories.first.statusName, 'Hoàn thành');

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.id, 'an-tinh-chon-man-loan');
    expect(detail.author, 'Quế Hoa Thiêm Kính');
    expect(detail.genres, contains('Ngôn Tình'));
    expect(detail.poster.url, contains('8cache.com'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 2, reason: 'danh sách chương sắp giảm dần');
    expect(chapters.last.id, 'an-tinh-chon-man-loan/chuong-1');

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs, contains('Đoạn một của chương truyện.'));
  });

  test('search + categories', () async {
    final found = await backend.searchStories('tu tien');
    expect(found, isNotEmpty);

    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Ngôn Tình'));
  });
}
