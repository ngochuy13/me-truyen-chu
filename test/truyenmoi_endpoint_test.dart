import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenmoi/truyenmoi_backend.dart';
import 'package:metruyen_moi/services/sources/truyenmoi/truyenmoi_site.dart';

/// Endpoint test cho nguồn **Truyện Mới** (`truyenmoi.app`) — MockClient trả
/// HTML SSR của site Laravel:
/// - Danh sách: các `<article itemscope itemtype="...Book">` với
///   `<a href=".../truyen/{slug}" title="{tên}">`, `<img src="{bìa}">`,
///   chấm trạng thái + text, `<span itemprop="numberOfPages">`.
/// - Detail: `<h1>`, `Tác giả:` + link `/tac-gia/`, `Thể loại:` + link
///   `/truyen/the-loai/`, `Số chương:`, `Tình trạng:` badge, `og:description`.
/// - Chương: các `<a href=".../chuong-{n}">` trên trang chi tiết.
/// - Nội dung: `<div id="chapter-content">` bọc các `<p>`.
void main() {
  late TruyenMoiBackend backend;
  final calls = <http.Request>[];

  const cover = 'https://img.example.com/cover.webp';
  const listHtml =
      '''
<html><head><title>Đọc truyện - Truyện Mới</title></head>
<body>
<nav>
<ul>
<li><a href="https://truyenmoi.app/truyen/the-loai/tien-hiep">Tiên Hiệp</a></li>
<li><a href="https://truyenmoi.app/truyen/the-loai/ngon-tinh">Ngôn Tình</a></li>
</ul>
</nav>
<div class="grid">
<article class="h-full" itemscope itemtype="https://schema.org/Book"><a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai" data-event-label="Quang Âm Chi Ngoại" title="Quang Âm Chi Ngoại" itemprop="url"><figure><img src="$cover" itemprop="image"></figure><p><span itemprop="name">Quang Âm Chi Ngoại</span></p><p><span class="status status-success" aria-label="Đang ra"></span> Hoàn thành </p><p><span itemprop="numberOfPages">2560 chương</span></p></a></article>
<article class="h-full" itemscope itemtype="https://schema.org/Book"><a href="https://truyenmoi.app/truyen/te-vu" data-event-label="Tế Vũ" title="Tế Vũ" itemprop="url"><figure><img src="$cover" itemprop="image"></figure><p><span itemprop="name">Tế Vũ</span></p><p><span class="status" aria-label="Đang ra"></span> Đang ra </p><p><span itemprop="numberOfPages">120 chương</span></p></a></article>
</div>
</body></html>
''';

  const detailHtml = '''
<html><head><title>Quang Âm Chi Ngoại - Truyện Mới</title>
<meta property="og:description" content="Tháng ba, đầu mùa xuân. Mây đen mù mịt khắp trời.">
</head>
<body>
<main>
<h1> Quang Âm Chi Ngoại </h1>
<ul>
<li><div>Tác giả:</div><a title="Danh sách truyện của tác giả Nhĩ Căn" href="https://truyenmoi.app/tac-gia/nhi-can"> Nhĩ Căn </a></li>
<li class="flex gap-3 text-sm w-full"><div>Thể loại:</div><div class="flex flex-wrap gap-2"><a href="https://truyenmoi.app/truyen/the-loai/tien-hiep" class="badge badge-md text-xs"> Tiên Hiệp </a></div></li>
<li><div>Số chương:</div><div class="text-base font-semibold"> 2560 </div></li>
<li><div>Tình trạng:</div><span class="badge text-xs badge-success"> Hoàn thành </span></li>
<li><div>Lượt đọc:</div><span class="text-sm font-semibold"> 349,740 </span></li>
</ul>
<a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai/chuong-1" class="btn"><span>Đọc từ đầu</span></a>
<div class="grid grid-cols-1">
<a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai/chuong-5">Chương 5</a>
<a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai/chuong-4">Chương 4</a>
</div>
</main>
</body></html>
''';

  const chapterHtml = '''
<html><head><title>Quang Âm Chi Ngoại - Chương 1: Còn Sống</title></head>
<body>
<main>
<a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai/chuong-1">prev</a>
<a href="https://truyenmoi.app/truyen/quang-am-chi-ngoai/chuong-2">next</a>
<div id="chapter-content" class="chapter-content" style="font-size: 1.25rem;"><p>Tấm gương nát bấy, từng vết nứt vỡ xuất hiện.Ngay sau đó, hắn nhoáng một cái, phi nhanh đi xa.</p><p>Mặt trời lặn, bóng đêm bao trùm đại địa.</p></div>
</main>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenMoiBackend(
      site: kTruyenMoiSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path.isEmpty || path == '/') {
          return http.Response(listHtml, 200, headers: html);
        }
        if (path.startsWith('/truyen/the-loai/')) {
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

  test('categories parsed from homepage nav', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Tiên Hiệp'));
  });

  test('sorts -> browse uses homepage', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(
      calls.first.url.path,
      anyOf(isEmpty, '/'),
      reason: 'latest -> trang chủ',
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'quang-am-chi-ngoai');
  });

  test('browse -> detail -> chapters -> content', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'quang-am-chi-ngoai');
    expect(stories.first.name, 'Quang Âm Chi Ngoại');
    expect(stories.first.statusName, 'Hoàn thành');
    expect(stories.first.chapterCount, greaterThan(0));
    expect(stories.first.poster.url, cover);

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.author, 'Nhĩ Căn');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.chapterCount, 2560);
    expect(detail.genres, contains('Tiên Hiệp'));
    expect(detail.viewCount, greaterThan(0));
    expect(detail.synopsis, contains('Tháng ba'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 5);
    expect(chapters.last.id, 'quang-am-chi-ngoai/chuong-1');

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Tấm gương nát bấy'));
  });
}
