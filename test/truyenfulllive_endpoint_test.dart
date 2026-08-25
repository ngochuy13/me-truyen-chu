import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenfulllive/truyenfulllive_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfulllive/truyenfulllive_site.dart';

/// Endpoint test cho nguồn **truyenfull.live** — MockClient trả HTML đúng markup
/// SSR của họ truyenfull:
/// - Danh sách: `<div class="row" itemscope ...Book>` với `.truyen-title`,
///   `.author`, `.label-full`, `.lazyimg[data-image]` và link `/chuong-{n}`.
/// - Detail: `<h3 class="title" itemprop="name">` + `<a itemprop="author">` +
///   `Trạng thái:` + `/the-loai/` + `itemprop="description"` (+ `<p class="mt-5">`).
/// - Chương: link `.../{slug}/chuong-{n}/` trên trang chi tiết.
/// - Nội dung: trang chương chứa các `<p class="mt-5 font-normal">`.
/// - Search: `/tim-kiem?tukhoa=` trả danh sách HTML.
void main() {
  late TruyenFullLiveBackend backend;
  final calls = <http.Request>[];

  const cover = 'https://lh3.google.com/d/abc';
  const listPage =
      '''
<div class="list list-truyen col-xs-12">
<div class="row" itemscope itemtype="https://schema.org/Book">
<div class="col-xs-3"><div><div data-image="$cover" data-classname="cover" data-alt="X" class="lazyimg"></div></div></div>
<div class="col-xs-7"><div>
<h3 class="truyen-title" itemprop="name"><a href="https://truyenfull.live/tro-choi-hac-son-duong-ii-zhihu/" title="Trò Chơi Hắc Sơn Dương II - Zhihu" itemprop="url">Trò Chơi Hắc Sơn Dương II - Zhihu</a></h3>
<span class="label-title label-new"></span><span class="label-title label-full"></span>
<span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span> Zhihu</span>
</div></div>
<div class="col-xs-2 text-info"><div><a href="https://truyenfull.live/tro-choi-hac-son-duong-ii-zhihu/chuong-28/" title="... Chương 28"><span class="chapter-text"><span>Chương </span></span>28</a></div></div>
</div>
</div>
<a href="https://truyenfull.live/the-loai/tien-hiep/">Tiên Hiệp</a>
<a href="https://truyenfull.live/the-loai/kiem-hiep/">Kiếm Hiệp</a>
''';

  const detailPage = '''
<html><head><title>Trò Chơi Hắc Sơn Dương II - Zhihu | Truyenfull</title></head>
<body>
<h3 class="title" itemprop="name">Trò Chơi Hắc Sơn Dương II - Zhihu</h3>
<div class="info"><div><h3>Tác giả:</h3><a itemprop="author" href="https://truyenfull.live/tac-gia/zhihu/" title="Zhihu">Zhihu</a></div>
<div><h3>Trạng thái:</h3><span class="text-success">Full</span></div></div>
<div>
<a href="https://truyenfull.live/tro-choi-hac-son-duong-ii-zhihu/chuong-1/">Chương 1</a>
<a href="https://truyenfull.live/tro-choi-hac-son-duong-ii-zhihu/chuong-28/">Chương 28</a>
<a href="https://truyenfull.live/the-loai/tien-hiep/">Tiên Hiệp</a>
<a href="https://truyenfull.live/the-loai/ngon-tinh/">Ngôn Tình</a>
<div itemprop="description"><p class="mt-5 font-normal">Mở đầu câu chuyện.</p><p class="mt-5 font-normal">Đoạn kế tiếp.</p></div>
</div>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Trò Chơi Hắc Sơn Dương II - Zhihu - Chương 1 | Truyenfull</title></head>
<body>
<div id="chapter-c" class="chapter-c" itemprop="articleBody"><div id="ads-chapter-top"></div>
<p>Đoạn một nội dung chương truyện.</p>
<p>Đoạn hai nội dung chương truyện.</p>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenFullLiveBackend(
      site: kTruyenFullLiveSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path.startsWith('/tim-kiem')) {
          return http.Response(listPage, 200, headers: html);
        }
        if (path.startsWith('/danh-sach/')) {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/the-loai/tien-hiep') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path.contains('/chuong-')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (RegExp(r'^/[a-z0-9-]+$').hasMatch(path)) {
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
    expect(stories.first.id, 'tro-choi-hac-son-duong-ii-zhihu');
    expect(stories.first.name, 'Trò Chơi Hắc Sơn Dương II - Zhihu');
    expect(stories.first.author, 'Zhihu');
    expect(stories.first.statusName, 'Hoàn thành');
    expect(stories.first.latestIndex, 28);

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.author, 'Zhihu');
    expect(detail.genres, contains('Tiên Hiệp'));
    expect(detail.synopsis, contains('Mở đầu'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 28, reason: 'danh sách chương sắp giảm dần');
    expect(chapters.last.id, 'tro-choi-hac-son-duong-ii-zhihu/chuong-1');

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, 'Đoạn một nội dung chương truyện.');
  });

  test('search + categories', () async {
    final found = await backend.searchStories('zhihu');
    expect(found, isNotEmpty);

    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Tiên Hiệp'));
  });
}
