import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/aztruyen/aztruyen_backend.dart';
import 'package:metruyen_moi/services/sources/aztruyen/aztruyen_site.dart';

/// Endpoint test cho nguồn **AzTruyen** (`aztruyen.top`) — SSR, thẻ
/// `div.col-md-6.story`. Fixture cắt từ markup thật (đã cào 2026-09-30), giữ
/// nguyên icon `<svg>` chen giữa để regex phải chịu được.
void main() {
  late AzTruyenBackend backend;
  final requested = <Uri>[];

  const svg =
      '<svg width="14px" height="14px" viewBox="0 0 24 24"><path d="M11 15C10"></path></svg>';

  String card({
    required String id,
    required String name,
    required String author,
    required String parts,
    bool full = false,
    String desc = 'Giới thiệu ngắn…',
  }) =>
      '''
<div class="col-sm-12 col-md-6 story"> <a href="https://aztruyen.top/$id/" class="thumbnail" title="$name"><img src="https://aztruyen.top/images-135x203/$id.webp" data-src="https://aztruyen.top/images/$id.webp" alt="$name">${full ? '<span class="full-label"></span>' : ''}</a>            <div class="text">
                <h2 class="crop-text-2" itemprop="name"><a href="https://aztruyen.top/$id/" title="$name">$name</a></h2>
                <div class="content-story">
                    <p class="crop-text-1 color-gray user">$svg <span itemprop="name"><a href="https://aztruyen.top/tac-gia/$author/" rel="author">$author</a> </span></p>
                    <div class="meta">
                    <span class="read-count">$svg 503,450</span>
                    <span class="vote-count">$svg 24,399</span>
                    <span class="part-count">$svg $parts</span>
                     </div>
                    <p class="crop-text-2 desc">$desc</p></div></div></div>''';

  const sidebar = '''
<div class="col-lg-3 col-md-12 col-sm-12 sidebar"> <div class="box_sidebar row"> <div class="title">Truyện ngẫu nhiên</div>
<div class="top-stories"><ul><li class="story-top"><h3 class="titles"><a href="https://aztruyen.top/tlvm2-1392700/" title="TLVM2">TLVM2</a></h3></li></ul></div></div>
<div class="box_sidebar row categories"> <div class="title">Thể loại</div>
<div class="list_categories col-xs-6 categories_hot"> <a href="https://aztruyen.top/the-loai/fanfiction/" title="Fan Fiction">Fan Fiction</a></div>
<div class="list_categories col-xs-6 "> <a href="https://aztruyen.top/the-loai/dam-my/" title="Đam Mỹ">Đam Mỹ</a></div></div></div>''';

  // Trang chủ: menu thể loại có `<svg>` trước tên, hai dải liền nhau, cột phải
  // có truyện ngẫu nhiên (không được lọt vào danh sách).
  final homePage =
      '''
<html><head><title>AzTruyen - Đọc Truyện Online</title></head><body>
<ul class="megamenu-list list-col-4"><li class=""> <a href="https://aztruyen.top/the-loai/truyen-teen/">$svg Truyện Teen</a></li><li class=""> <a href="https://aztruyen.top/the-loai/dam-my/">$svg Đam Mỹ</a></li></ul>
<div class="row storylist"><div class="title">$svg Top Truyện Hay</div>
${card(id: 'texfic-gian-doi-375268856', name: '[TEXFIC] Giận dỗi', author: 'mindy_55', parts: '78', full: true)}
</div></div>
<div class="row storylist"><div class="title">$svg Truyện mới cập nhật</div>
${card(id: 'hoc-duong-noi-loan-412771424', name: 'HỌC ĐƯỜNG NỔI LOẠN', author: 'kaa_08', parts: '12')}
${card(id: 'trong-sinh-mat-the-重回末世-124454225', name: 'Trọng sinh mạt thế 重回末世', author: 'Lai_Gia', parts: '193', full: true)}
</div></div>
$sidebar
</body></html>''';

  String catPage(String first) =>
      '''
<html><head><title>Thể loại Đam Mỹ</title></head><body>
<div class="row storylist"><div class="title"> Đam Mỹ <div class="select-right"> <select class="form-control"> <option value="https://aztruyen.top/the-loai/dam-my/" selected="selected">Truyện hot</option> <option value="https://aztruyen.top/the-loai/dam-my/?filter=new" >Truyện mới</option> </select></div></div>
${card(id: first, name: 'Truyện $first', author: 'NTHTran', parts: '26')}
<div class="pagination-control"><ul class="page"><li class="active"><a href="#">1</a></li><li><a href="https://aztruyen.top/the-loai/dam-my/?page=2">2</a></li></ul></div> </div></div>
$sidebar
</body></html>''';

  final searchPage =
      '''
<html><head><title>Tổng hợp truyện tiên tri</title></head><body>
<div class="row storylist"><div class="title"> 68,752 Truyện </div>
${card(id: 'drarry-loi-tien-tri-tu-ung-nghiem-finished-188521204', name: '[Drarry] Lời tiên tri tự ứng nghiệm', author: 'lacda06', parts: '1,204')}
</div>
$sidebar
</body></html>''';

  final authorPage =
      '''
<html><head><title>Tác giả huyetnuongtu</title></head><body>
<div class="row storylist"> <div class="title"> <div class="menu_search"> <div class="pull-left">huyetnuongtu</div> </div> </div>
${card(id: 'phuc-hac-cuong-nu-201022398', name: 'Phúc Hắc Cuồng Nữ', author: 'huyetnuongtu', parts: '200')}
${card(id: 'thien-tai-trieu-hoi-su-120443534', name: 'Thiên Tài Triệu Hồi Sư', author: 'huyetnuongtu', parts: '200')}
</div>
$sidebar
</body></html>''';

  // Trang lỗi của site: vẫn 200, chỉ đổi tiêu đề.
  const errorPage =
      '<html><head><title>Trang lỗi hoặc không tồn tại! Vui lòng thử lại...</title></head><body></body></html>';

  // Chi tiết: khối "Chương mới nhất" lặp chương cuối trước mục lục đầy đủ;
  // tên chương tự đặt ("Intro", "1", "29/8"); dải "Có thể bạn thích?" ở cuối.
  final detailPage =
      '''
<html><head><title>[TEXFIC] Giận dỗi</title></head><body>
<div id="story-detail" class="box_stories row" itemscope="" itemtype="http://schema.org/Book">
  <div class="center thumb"><img src="https://aztruyen.top/images/texfic-gian-doi-375268856.webp" itemprop="image" class="cover" alt="[TEXFIC] Giận dỗi"></div>
  <div class="infos">
    <p class="author">$svg <span><a itemprop="author" href="https://aztruyen.top/tac-gia/mindy_55/" title="mindy_55">mindy_55</a> </span></p>
    <p class="story_categories">$svg <span> <a href="https://aztruyen.top/the-loai/hai-huoc/" itemprop="genre" title="Hài Hước">Hài Hước</a> </span> <span> <a href="https://aztruyen.top/the-loai/fanfiction/" itemprop="genre" title="Fan Fiction">Fan Fiction</a> </span></p>
    <p class="story_completed text-success">$svg Hoàn thành</p>
  </div>
  <h1 itemprop="name" class="title">[TEXFIC] Giận dỗi</h1>
  <div class="rate">                <div class="small"><em><strong><span>503,450</span></strong> <span class="text-muted">lượt đọc</span> / <strong><span>24,399</span></strong> <span class="text-muted">lượt thích</span></em></div></div>
  <div class="description show" itemprop="description">                <p>​Bùng binh tại đại học LCK<br /><br />xin phép đc bắt đầu!!!</p>                <div class="tag-meta"> Tags: <a href="https://aztruyen.top/tim-kiem/lck" class="tag-item">#lck</a></div></div>
</div>
<div class="box_stories" id="chapters"> <div class="title">$svg Chương mới nhất</div> <ul class="chapters"> <li class="listc"> <a href="https://aztruyen.top/texfic-gian-doi-375268856/thong-bao-1498078683/" title="Thông báo">Thông báo</a></li> </ul> </div>
<div class="box_stories" id="chapters"> <div class="title">$svg Danh sách chương</div>        <ul class="chapters">
  <li class="listc"> <a href="https://aztruyen.top/texfic-gian-doi-375268856/intro-1470818656/" title="Intro">Intro</a></li><li class="listc"> <a href="https://aztruyen.top/texfic-gian-doi-375268856/1-1470874799/" title="1">1</a></li><li class="listc"> <a href="https://aztruyen.top/texfic-gian-doi-375268856/29-8-1473144819/" title="29/8">29/8</a></li><li class="listc"> <a href="https://aztruyen.top/texfic-gian-doi-375268856/thong-bao-1498078683/" title="Thông báo">Thông báo</a></li>
</ul> </div>
<div class="row storylist"><div class="title"> Có thể bạn thích?</div>
${card(id: 'eabo-vkook-possession-311121211', name: 'EABO | Vkook', author: 'uJewel', parts: '143')}
</div>
$sidebar
</body></html>''';

  // Chương giữa: có cả trước/sau, đoạn mở bằng zero-width space, mục lục nhúng
  // trong script nhảy chương.
  final chapterPage =
      '''
<html><head><title>Đọc truyện [TEXFIC] Giận dỗi - 1</title></head><body>
<div class="chapter-header">            <h2 class="chapter-title" id="chapter">1</h2>        </div>
<div class="chapter-button">            <a role="button" href="https://aztruyen.top/texfic-gian-doi-375268856/intro-1470818656/" title="Intro" class="prevChapter">$svg Trước</a>
  <a role="button" href="https://aztruyen.top/texfic-gian-doi-375268856/29-8-1473144819/" title="29/8" class="nextChapter">Sau $svg</a> </div>
<div class="chapter-content">             <p><br>​Căn phòng ngủ ở tầng ba.</p><p>&quot;Tôi cảnh cáo cô trước.&quot;</p><p> </p><p>Orm dừng tay.</p>         </div>        <p class="chapter-end"> Bạn đang đọc truyện trên: <span style="color: blue;">AzTruyen.Top</span> </p>
<script>var jsonData = [{"id":1470818656,"url":"https:\\/\\/aztruyen.top\\/x\\/","title":"Intro"},{"id":1470874799,"url":"https:\\/\\/aztruyen.top\\/y\\/","title":"1"},{"id":1473144819,"url":"https:\\/\\/aztruyen.top\\/z\\/","title":"29\\/8"}];</script>
</body></html>''';

  // Chương đầu kiểu "texfic": chỉ có ảnh, nút trước bị vô hiệu (`href="#"`).
  final imageChapterPage =
      '''
<html><body>
<div class="chapter-button"> <a role="button" href="#" title="" class="prevChapter disabled">$svg Trước</a> <a role="button" href="https://aztruyen.top/texfic-gian-doi-375268856/1-1470874799/" title="1" class="nextChapter">Sau </a> </div>
<div class="chapter-content"> <p data-media-type="image" style="text-align:center;"><img src="https://aztruyen.top/images/abc.webp"></p> </div> <p class="chapter-end"> Bạn đang đọc truyện trên: AzTruyen.Top </p>
</body></html>''';

  setUp(() {
    requested.clear();
    backend = AzTruyenBackend(
      site: kAzTruyenSite,
      client: MockClient((req) async {
        requested.add(req.url);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final p = Uri.decodeFull(req.url.path);
        final q = req.url.queryParameters;
        final body = switch (p) {
          '/' => homePage,
          '/the-loai/dam-my/' when q['filter'] == 'new' => catPage(
            'loi-tien-tri-416565560',
          ),
          '/the-loai/dam-my/' when q['page'] == '99' => errorPage,
          '/the-loai/dam-my/' => catPage('dm-np-edit-phao-hoi-416409133'),
          '/tim-kiem/tiên+tri' => searchPage,
          '/tac-gia/huyetnuongtu/' => authorPage,
          '/texfic-gian-doi-375268856/' => detailPage,
          '/texfic-gian-doi-375268856/1-1470874799/' => chapterPage,
          '/texfic-gian-doi-375268856/intro-1470818656/' => imageChapterPage,
          _ => errorPage,
        };
        return http.Response(body, 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  const damMy = Category(id: 'dam-my', name: 'Đam Mỹ', slug: 'dam-my');

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('aztruyen'));
  });

  test('browse = home sections, sidebar excluded, page 2 empty', () async {
    final latest = await backend.fetchStories(filter: const StoryFilter());
    expect(latest.map((s) => s.id), [
      'hoc-duong-noi-loan-412771424',
      'trong-sinh-mat-the-重回末世-124454225',
    ]);
    final first = latest.first;
    expect(first.name, 'HỌC ĐƯỜNG NỔI LOẠN');
    expect(first.author, 'kaa_08');
    expect(first.authorId, 'kaa_08');
    // Ưu tiên ảnh gốc `data-src` hơn thumbnail `images-135x203`.
    expect(
      first.poster.url,
      'https://aztruyen.top/images/hoc-duong-noi-loan-412771424.webp',
    );
    expect(first.chapterCount, 12);
    expect(first.viewCount, 503450);
    expect(first.voteCount, 24399);
    expect(first.statusName, isEmpty);
    expect(first.synopsis, 'Giới thiệu ngắn');
    expect(latest.last.statusName, 'Hoàn thành');

    final hot = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.mostRead),
    );
    expect(hot.single.id, 'texfic-gian-doi-375268856');

    final requests = requested.length;
    expect(
      await backend.fetchStories(filter: const StoryFilter(), page: 2),
      isEmpty,
    );
    expect(requested, hasLength(requests)); // không gọi mạng thừa
  });

  test('category: latest = ?filter=new, mostRead = default, paged', () async {
    final latest = await backend.fetchStories(
      filter: const StoryFilter(category: damMy),
    );
    expect(latest.single.id, 'loi-tien-tri-416565560');
    expect(requested.last.query, 'filter=new');

    final hot = await backend.fetchStories(
      filter: const StoryFilter(category: damMy, sort: SortOption.mostRead),
      page: 2,
    );
    expect(hot.single.id, 'dm-np-edit-phao-hoi-416409133');
    expect(requested.last.query, 'page=2');

    await backend.fetchStories(
      filter: const StoryFilter(category: damMy),
      page: 3,
    );
    expect(requested.last.query, 'filter=new&page=3');

    // Hết trang: site trả trang lỗi 200 -> danh sách rỗng.
    final past = await backend.fetchStories(
      filter: const StoryFilter(category: damMy, sort: SortOption.mostRead),
      page: 99,
    );
    expect(past, isEmpty);
  });

  test('search encodes keyword as query component', () async {
    final found = await backend.searchStories('  tiên tri ');
    expect(found.single.name, contains('Lời tiên tri'));
    expect(found.single.chapterCount, 1204);
    expect(requested.last.toString(), contains('/tim-kiem/ti%C3%AAn+tri'));

    await backend.searchStories('tiên tri', page: 2);
    expect(requested.last.query, 'page=2');
    expect(await backend.searchStories('   '), isEmpty);
  });

  test('author page lists all stories once', () async {
    final stories = await backend.fetchStoriesByAuthor('huyetnuongtu');
    expect(stories, hasLength(2));
    expect(stories.last.name, 'Thiên Tài Triệu Hồi Sư');
    expect(
      await backend.fetchStoriesByAuthor('huyetnuongtu', page: 2),
      isEmpty,
    );
  });

  test('categories read from menu + sidebar, deduped', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), ['truyen-teen', 'dam-my', 'fanfiction']);
    expect(cats.first.name, 'Truyện Teen');
    expect(cats.last.name, 'Fan Fiction');
  });

  test('detail -> full chapters -> select list -> content', () async {
    final detail = await backend.fetchStoryDetail('texfic-gian-doi-375268856');
    expect(detail.name, '[TEXFIC] Giận dỗi');
    expect(detail.author, 'mindy_55');
    expect(detail.authorId, 'mindy_55');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.genres, ['Hài Hước', 'Fan Fiction']);
    expect(detail.poster.url, contains('/images/texfic-gian-doi-375268856'));
    expect(detail.viewCount, 503450);
    expect(detail.voteCount, 24399);
    expect(
      detail.synopsis,
      'Bùng binh tại đại học LCK\nxin phép đc bắt đầu!!!',
    );
    expect(detail.chapterCount, 4);

    final chapters = await backend.fetchChapters(detail.id);
    // Chỉ mục lục đầy đủ — không lặp khối "Chương mới nhất".
    expect(chapters.map((c) => c.index), [1, 2, 3, 4]);
    expect(chapters.map((c) => c.name), [
      'Intro',
      'Chương 1',
      '29/8',
      'Thông báo',
    ]);
    expect(chapters[1].id, 'texfic-gian-doi-375268856/1-1470874799');
    expect(await backend.fetchChapters(detail.id, page: 2), isEmpty);

    final select = await backend.fetchChapterSelectList(detail.id);
    expect(select.map((c) => c.number), [1, 2, 3, 4]);

    final content = await backend.fetchChapterContent(chapters[1].id);
    expect(content.bookId, detail.id);
    expect(content.index, 2);
    expect(content.name, '1');
    expect(content.paragraphs, [
      'Căn phòng ngủ ở tầng ba.',
      '"Tôi cảnh cáo cô trước."',
      'Orm dừng tay.',
    ]);
    expect(content.prevId, 'texfic-gian-doi-375268856/intro-1470818656');
    expect(content.nextId, 'texfic-gian-doi-375268856/29-8-1473144819');
  });

  test('image-only chapter and missing story raise ApiException', () async {
    await expectLater(
      backend.fetchChapterContent('texfic-gian-doi-375268856/intro-1470818656'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('hình ảnh'),
        ),
      ),
    );
    await expectLater(
      backend.fetchStoryDetail('khong-ton-tai-1'),
      throwsA(isA<ApiException>()),
    );
  });
}
