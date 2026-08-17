import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/sautruyen/sautruyen_backend.dart';
import 'package:metruyen_moi/services/sources/sautruyen/sautruyen_site.dart';

/// Endpoint test cho nguồn **Sâu Truyện** (`sautruyen.com`) — MockClient trả
/// HTML SSR của site Next.js:
/// - Danh sách: các `<article class="group ...">` với `<a href="/truyen/{slug}">`,
///   `<img alt="{tên}" src="{bìa}">`.
/// - Detail: `<title>`, `Tác giả: ` + tên, `aria-label="Trạng thái: ..."`,
///   `aria-label="Số chương: ..."`, link `/the-loai/`, `og:description`.
/// - Chương: các `<a href=".../chuong-{n}-{tieu-de}">` trên trang chi tiết.
/// - Nội dung: khối `<div data-reading-content="true">` bọc các `<p>`.
void main() {
  late SauTruyenBackend backend;
  final calls = <http.Request>[];

  const cover = 'https://img.example.com/cover.webp';
  const listHtml = '''
<html><head><title>Đọc truyện online - Sâu Truyện</title></head>
<body>
<nav><a href="/the-loai/ngon-tinh">Ngôn tình</a><a href="/the-loai/trung-sinh">Trùng sinh</a></nav>
<main>
<div class="grid grid-cols-2">
<article class="group min-w-0"><a aria-label="Mở truyện Nguyệt Ảnh Trầm Cung" href="/truyen/nguyet-anh-tram-cung"><img alt="Nguyệt Ảnh Trầm Cung" src="$cover"/></a></article>
<article class="group min-w-0"><a aria-label="Mở truyện Tế Vũ" href="/truyen/te-vu"><img alt="Tế Vũ" src="$cover"/></a></article>
</div>
</main>
</body></html>
''';

  const detailHtml = '''
<html><head><title>Nguyệt Ảnh Trầm Cung - Sâu Truyện</title>
<meta property="og:description" content="Tạ Nguyệt Ảnh - con gái vị của Thượng thư Bộ Hình bị oan khuất.">
</head>
<body>
<main>
<p>Tác giả: <!-- -->Em Sâu</p>
<div aria-label="Trạng thái: Hoàn thành" title="Trạng thái: Hoàn thành"></div>
<div aria-label="Số chương: 8 chương"></div>
<section><h2>Thể loại</h2>
<div class="mt-3 grid gap-2"><a href="/the-loai/ngon-tinh">Ngôn tình</a><a href="/the-loai/trung-sinh">Trùng sinh</a></div>
</section>
<a href="/truyen/nguyet-anh-tram-cung/chuong-8-hoang-hau">Chương 8</a>
<a href="/truyen/nguyet-anh-tram-cung/chuong-1-tram-cai-hoa-mai">Chương 1</a>
</main>
</body></html>
''';

  const chapterHtml = '''
<html><head><title>Chương 1: Trâm cài hoa mai - Nguyệt Ảnh Trầm Cung - Sâu Truyện</title></head>
<body>
<header>...nav...</header>
<div data-reading-content="true" data-copy-protected="true" class="chapter-content"><p>Mùa đông năm thứ năm niên hiệu Thiên Thành, tháng Chạp rét như cắt da.</p><p>Trong Trường Xuân cung, tôi thắp ba nén hương trước bài vị của cha.</p></div>
<footer>...footer...</footer>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = SauTruyenBackend(
      site: kSauTruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path == '/' || path.isEmpty) {
          return http.Response(listHtml, 200, headers: html);
        }
        if (path.startsWith('/the-loai/')) {
          return http.Response(listHtml, 200, headers: html);
        }
        if (path.contains('/chuong-')) {
          return http.Response(chapterHtml, 200, headers: html);
        }
        if (path.startsWith('/truyen/')) {
          return http.Response(detailHtml, 200, headers: html);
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
    expect(stories.first.id, 'nguyet-anh-tram-cung');
    expect(stories.first.name, 'Nguyệt Ảnh Trầm Cung');

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.author, 'Em Sâu');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.chapterCount, 8);
    expect(detail.genres, contains('Ngôn tình'));
    expect(detail.synopsis, contains('Tạ Nguyệt Ảnh'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 8, reason: 'danh sách chương sắp giảm dần');
    expect(
      chapters.last.id,
      'nguyet-anh-tram-cung/chuong-1-tram-cai-hoa-mai',
    );

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Mùa đông năm thứ năm'));
  });

  test('categories', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Ngôn tình'));
  });
}
