import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_backend.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_site.dart';

/// Endpoint test cho nguồn **Truyện Đọc** (`truyendoc.vn`) — MockClient.
void main() {
  late TruyenDocBackend backend;
  final calls = <http.Request>[];

  const homePage = '''
<ul class="book-list">
  <li><a href="https://truyendoc.vn/truyen/ba-y-thien-ha/"><img src="https://truyendoc.vn/wp-content/uploads/ba.jpg" alt="Bá Y Thiên Hạ"><span class="book-name">Bá Y Thiên Hạ</span></a></li>
</ul>
''';

  const detailPage = '''
<h1 class="book-title">THÔNG TIN TRUYỆN</h1>
<div class="book-info"><div class="book-info-left">
  <div class="book-thumb"><img src="https://truyendoc.vn/wp-content/uploads/ba.jpg"></div>
  <div><strong>Tác giả:</strong> <a href="https://truyendoc.vn/tac-gia/doc-co-lanh-gia">Độc Cô Lãnh Giả</a></div>
  <div><strong>Thể loại:</strong> <a href="https://truyendoc.vn/the-loai/di-gioi/">Dị Giới</a></div>
  <div><strong>Trạng thái:</strong> Đầy đủ</div>
</div>
<div class="book-info-right"><div class="book-name">Bá Y Thiên Hạ</div><div><b>Synopsis.</b></div></div></div>
<ul class="chapter-list">
  <li><a href="https://truyendoc.vn/xem/ba-y-thien-ha/chuong-1-bao-vu/" rel="bookmark" title="Chương 1: Bạo Vũ">Chương 1: Bạo Vũ</a></li>
</ul>
''';

  const chapterPage = '''
<div class="next-post-link"><a href="https://truyendoc.vn/xem/ba-y-thien-ha/chuong-2/?rel=next" rel="next">Chương tiếp</a></div>
<div class="post__detail"><h1 class="book-title">Chương 1: Bạo Vũ</h1><div class="post__detail__cnt"><p>Đoạn một.</p><p>Đoạn hai.</p></div></div>
''';

  setUp(() {
    calls.clear();
    backend = TruyenDocBackend(
      site: kTruyenDocSite,
      client: MockClient((req) async {
        calls.add(req);
        final path = req.url.path;
        http.Response html(String body) => http.Response(
              body,
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
        if (path.startsWith('/xem/')) return html(chapterPage);
        if (path.startsWith('/truyen/')) return html(detailPage);
        return html(homePage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET / (homepage), page>1 rỗng', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(1));
    expect(stories.first.id, 'ba-y-thien-ha');
    expect(calls.last.url.path, '/');

    final page2 = await backend.fetchStories(
      filter: const StoryFilter(),
      page: 2,
    );
    expect(page2, isEmpty);
  });

  test('searchStories: tắt (trả rỗng)', () async {
    expect(await backend.searchStories('thien'), isEmpty);
    expect(calls, isEmpty); // không gọi network
  });

  test('fetchStoryDetail: GET /truyen/{slug}/', () async {
    final story = await backend.fetchStoryDetail('ba-y-thien-ha');
    expect(story.name, 'Bá Y Thiên Hạ');
    expect(story.author, 'Độc Cô Lãnh Giả');
    expect(calls.last.url.path, '/truyen/ba-y-thien-ha/');
  });

  test('fetchChapters: GET /truyen/{slug}/, bóc chương', () async {
    final chapters = await backend.fetchChapters('ba-y-thien-ha');
    expect(chapters, hasLength(1));
    expect(chapters.first.id, 'ba-y-thien-ha/chuong-1-bao-vu');
    expect(chapters.first.index, 1);
    expect(calls.last.url.path, '/truyen/ba-y-thien-ha/');
  });

  test('fetchChapterContent: GET /xem/{slug}/{chapter}/', () async {
    final id = 'ba-y-thien-ha/chuong-1-bao-vu';
    final cc = await backend.fetchChapterContent(id);
    expect(cc.bookId, 'ba-y-thien-ha');
    expect(cc.paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    expect(cc.nextId, 'ba-y-thien-ha/chuong-2');
    expect(calls.last.url.path, '/xem/ba-y-thien-ha/chuong-1-bao-vu/');
  });
}
