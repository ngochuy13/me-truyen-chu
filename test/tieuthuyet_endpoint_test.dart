import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/tieuthuyet/tieuthuyet_backend.dart';
import 'package:metruyen_moi/services/sources/tieuthuyet/tieuthuyet_site.dart';

/// Endpoint test cho nguồn **tieuthuyet.vn** — MockClient với HTML giống đúng
/// markup thật đã probe (Laravel, giao diện "truyengirl"). Khuôn:
/// - Danh sách: `<a class="listtruyen_item">` + `h3.listtruyen_item_title`.
/// - Detail `/{slug}`: `h1.title` + `itemprop="author"` + `a.chapter-link`.
/// - Chương `/{slug}/chuong-{n}`: `div.chapter-content#dynamic-content` +
///   `a#prev_chap` / `a#next_chap`.
void main() {
  late TieuthuyetBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div>
<a href="https://tieuthuyet.vn/ba-nam-sau-khi-roi-xuong-vach-nui" class="listtruyen_item" title="Ba Năm Sau Khi Rơi Xuống Vách Núi">
<div class="listtruyen_item_image_wrapper"><img src="https://tieuthuyet.vn/images/2026/08/ba-nam-sau-khi-roi-xuong-vach-nui.jpeg" alt="..." loading="lazy"></div>
<div class="listtruyen_item_caption"><h3 class="listtruyen_item_title"> Ba Năm Sau Khi Rơi Xuống Vách Núi </h3>
<div class="moi_meta"><span class="status-badge status-hoan-thanh">Hoàn thành</span><span> 82 chương</span></div>
</div></a>
<a href="https://tieuthuyet.vn/tu-nguyen-sa-bay" class="listtruyen_item" title="Tự Nguyện Sa Bẫy">
<div class="listtruyen_item_image_wrapper"><img src="https://tieuthuyet.vn/images/2026/07/tu-nguyen-sa-bay.jpeg" alt="..." loading="lazy"></div>
<div class="listtruyen_item_caption"><h3 class="listtruyen_item_title"> Tự Nguyện Sa Bẫy </h3>
<div class="moi_meta"><span class="status-badge status-dang-ra">Đang cập nhật</span><span> 41 chương</span></div>
</div></a>
</div>
<div><a href="https://tieuthuyet.vn/the-loai/tien-hiep">Tiên Hiệp</a>
<a href="https://tieuthuyet.vn/the-loai/huyen-huyen">Huyền Huyễn</a></div>
''';

  const detailPage = '''
<div class="profile-manga">
<div><h1 class="title" itemprop="name">Ba Năm Sau Khi Rơi Xuống Vách Núi</h1></div>
<div><img src="https://tieuthuyet.vn/images/2026/08/ba-nam-sau-khi-roi-xuong-vach-nui.jpeg" itemprop="image"></div>
<a itemprop="author" href="https://tieuthuyet.vn/tac-gia/nguyet-ha-diep-anh" title="Nguyệt Hạ Điệp Ảnh">Nguyệt Hạ Điệp Ảnh</a>
<div><a href="https://tieuthuyet.vn/the-loai/tien-hiep">Tiên Hiệp</a>
<a href="https://tieuthuyet.vn/the-loai/huyen-huyen">Huyền Huyễn</a></div>
<span class="status-badge status-hoan-thanh">Hoàn thành</span>
<div class="moi_desc"><span> 82 chương</span></div>
<div class="desc-text desc-text-full" itemprop="description"><p>Một câu chuyện về vách núi.</p></div>
</div>
<div class="chapter-wrapper">
<li><a href="https://tieuthuyet.vn/ba-nam-sau-khi-roi-xuong-vach-nui/chuong-2" title="Ba Năm Sau Khi Rơi Xuống Vách Núi - Chương 2: Nay đã khác xưa" class="chapter-link"><div class="chapter-wrapper">...</div></a></li>
<li><a href="https://tieuthuyet.vn/ba-nam-sau-khi-roi-xuong-vach-nui/chuong-1" title="Ba Năm Sau Khi Rơi Xuống Vách Núi - Chương 1: Chính là tại hạ" class="chapter-link"><div class="chapter-wrapper">...</div></a></li>
</div>
''';

  const chapterPage = '''
<title>Ba Năm Sau Khi Rơi Xuống Vách Núi - Chương 1: Chính là tại hạ | Tiểu Thuyết VN</title>
<script>
var contentData = {"content":"\\u0110o\\u1ea1n m\\u1ed9t c\\u1ee7a ch\\u01b0\\u01a1ng.\\r\\n\\r\\n\\u0110o\\u1ea1n hai c\\u1ee7a ch\\u01b0\\u01a1ng."};
</script>
<div class="chapter-content" id="dynamic-content"><!-- text injected by JS --></div>
<div class="chapter-nav">
<a class="btn btn-success disabled" href="javascript:void(0)" id="prev_chap"></a>
<a class="btn btn-success" href="https://tieuthuyet.vn/ba-nam-sau-khi-roi-xuong-vach-nui/chuong-2" title="Chương 2" id="next_chap"></a>
</div>
''';

  setUp(() {
    calls.clear();
    backend = TieuthuyetBackend(
      site: kTieuthuyetSite,
      client: MockClient((req) async {
        calls.add(req);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path.contains('/chuong-')) return html(chapterPage);
        if (path == '/ba-nam-sau-khi-roi-xuong-vach-nui' ||
            path == '/ba-nam-sau-khi-roi-xuong-vach-nui/') {
          return html(detailPage);
        }
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test(
    'fetchStories: GET list theo sort, bóc item danh sách + header AJAX',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      expect(stories, hasLength(2));
      expect(stories.first.id, 'ba-nam-sau-khi-roi-xuong-vach-nui');
      expect(stories.first.name, 'Ba Năm Sau Khi Rơi Xuống Vách Núi');
      expect(stories.first.chapterCount, 82);
      expect(calls.last.url.path, '/danh-sach/truyen-moi');
      expect(calls.last.headers['x-requested-with'], 'XMLHttpRequest');
    },
  );

  test('fetchStories: chọn thể loại -> GET /the-loai/{slug}', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'tien-hiep',
          name: 'Tiên Hiệp',
          slug: 'tien-hiep',
        ),
      ),
    );
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/the-loai/tien-hiep');
  });

  test('searchStories: GET /search?q=', () async {
    final stories = await backend.searchStories('vach');
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/search');
    expect(calls.last.url.queryParameters, {'q': 'vach', 'page': '1'});
  });

  test('fetchStoryDetail: GET /{slug}, bóc chi tiết', () async {
    final story = await backend.fetchStoryDetail(
      'ba-nam-sau-khi-roi-xuong-vach-nui',
    );
    expect(story.name, 'Ba Năm Sau Khi Rơi Xuống Vách Núi');
    expect(story.author, 'Nguyệt Hạ Điệp Ảnh');
    expect(story.authorId, 'nguyet-ha-diep-anh');
    expect(story.statusName, 'Hoàn thành');
    expect(story.genres, containsAll(['Tiên Hiệp', 'Huyền Huyễn']));
    expect(story.synopsis, contains('Một câu chuyện về vách núi'));
    expect(calls.last.url.path, '/ba-nam-sau-khi-roi-xuong-vach-nui');
  });

  test('fetchChapters: GET ?page_chapter=N, sắp tăng dần', () async {
    final chapters = await backend.fetchChapters(
      'ba-nam-sau-khi-roi-xuong-vach-nui',
    );
    expect(chapters, hasLength(2));
    expect(chapters.first.id, 'ba-nam-sau-khi-roi-xuong-vach-nui/chuong-1');
    expect(chapters.first.index, 1);
    expect(chapters.first.name, 'Chương 1: Chính là tại hạ');
    expect(calls.last.url.queryParameters, {'page_chapter': '1'});
  });

  test('fetchChapterContent: GET /{slug}/chuong-{n}', () async {
    final cc = await backend.fetchChapterContent(
      'ba-nam-sau-khi-roi-xuong-vach-nui/chuong-1',
    );
    expect(cc.bookId, 'ba-nam-sau-khi-roi-xuong-vach-nui');
    expect(cc.name, 'Chương 1: Chính là tại hạ');
    expect(cc.paragraphs, ['Đoạn một của chương.', 'Đoạn hai của chương.']);
    expect(cc.prevId, isNull);
    expect(cc.nextId, 'ba-nam-sau-khi-roi-xuong-vach-nui/chuong-2');
    expect(calls.last.url.path, '/ba-nam-sau-khi-roi-xuong-vach-nui/chuong-1');
  });

  test('fetchCategories: bóc thể loại từ trang chủ', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), containsAll(['tien-hiep', 'huyen-huyen']));
  });

  test('nguồn đọc chay: không tài khoản, không BXH', () async {
    await expectLater(
      backend.login('a@b.c', 'x'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(await backend.fetchRanking(type: LeaderboardType.overall), isEmpty);
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('x'), isNull);
    expect(calls, isEmpty);
  });
}
