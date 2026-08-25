import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenchutop/truyenchutop_backend.dart';
import 'package:metruyen_moi/services/sources/truyenchutop/truyenchutop_site.dart';

/// Endpoint test cho nguồn **Truyện Chữ Top** (`truyenchu.top`) — theme
/// vdtnovel (WordPress SSR):
/// - Lướt chung = trang chủ (`h3 itemprop="name"`); thể loại `/category/`
///   (`h3.truyen-title`); tìm kiếm `/search/`.
/// - Chi tiết `/{slug}/`: `h3.title`, `#id_post`, `#gioi-thieu-truyen`.
/// - Nội dung `/{slug}/chuong-{n}/`: `#chapter-c` ngắt dòng `<br>`, nav
///   `#prev_chap/#next_chap`.
/// - Danh sách chương trang 1 trong trang chi tiết; trang >1 qua
///   `POST admin-ajax` (form `tw_ajax`) trả JSON `list_chap`.
void main() {
  late TruyenChuTopBackend backend;
  final calls = <http.Request>[];

  // Home: thẻ `div.item` (itemprop name). Ngắt sót nếu regex lệch.
  const homePage = '''
<html><body>
<div class="panel panel-info"><div class="index-intro">
<div class="item top-1" itemscope itemtype="https://schema.org/Book">
<a href="https://truyenchu.top/mat-ngot-hon-nhan/" itemprop="url">
<img src="https://images.hsingh.app/?url=x.webp" class="item-img" itemprop="image" />
<div class="title"><h3 itemprop="name">Mật Ngọt Hôn Nhân</h3></div>
</a></div>
</div></div>
</body></html>
''';

  // Category / search: thẻ `div.row` (truyen-title).
  const listPage = '''
<html><body>
<div class="row" itemscope="" itemtype="https://schema.org/Book">
<div class="col-xs-3"><div><img src="https://images.hsingh.app/?url=a.webp" class="cover" alt="Mật Ngọt Hôn Nhân"></div></div>
<div class="col-xs-7"><div><span class="glyphicon glyphicon-book"></span>
<h3 class="truyen-title" itemprop="name"><a href="https://truyenchu.top/mat-ngot-hon-nhan/" title="Mật Ngọt Hôn Nhân" itemprop="url">Mật Ngọt Hôn Nhân</a></h3>
<span class="label-title label-success"></span>
<span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span>Cửu Mạch Ly</span>
</div></div>
<div class="col-xs-2 text-info"><div><a href="https://truyenchu.top/mat-ngot-hon-nhan/chuong-11">Chương 11</a></div></div>
</div>
</body></html>
''';

  const detailPage = '''
<html><head><link rel="shortlink" href="https://truyenchu.top/?p=273"/></head>
<body>
<div class="col-info-desc" itemscope="" itemtype="https://schema.org/Book">
<div class="title-list book-intro"><h2>Thông tin truyện</h2></div>
<h3 class="title" itemprop="name">Mật Ngọt Hôn Nhân</h3>
<input id="id_post" type="hidden" value="273">
<div class="info">
<div><h3><span class="glyphicon glyphicon-user"></span>&nbsp;Tác giả:</h3><a itemprop="author" href="https://truyenchu.top/tac-gia/cuu-mach-ly">Cửu Mạch Ly</a></div>
<div><h3>Thể loại:</h3><a itemprop="genre" href="https://truyenchu.top/category/ngon-tinh/">Ngôn Tình</a>,<a itemprop="genre" href="https://truyenchu.top/category/co-dai/">Cổ Đại</a></div>
<div><h3>Tình trạng:</h3><span class="label label-info">Đang tiến hành</span><span class="label label-success">11 Chương</span></div>
</div>
</div>
<div class="col-xs-12 col-sm-8 col-md-8 desc">
<div class="title-list"><h2>Giới thiệu</h2></div>
<div id="gioi-thieu-truyen" class="desc-text desc-text-full" itemprop="description">
<p>Tóm tắt câu chuyện mật ngọt hôn nhân.</p>
</div>
</div>
<div class="col-xs-12" id="list-chapter">
<div id="danh-sach-chuong" class="title-list"><h2>Danh sách Chương</h2></div>
<div class="row"><div class="col-xs-12 col-sm-6 col-md-6">
<ul class="list-chapter">
<li><a href="https://truyenchu.top/mat-ngot-hon-nhan/chuong-1"><span class="chapter-text">Chương 1: Xem mắt, lần đầu gặp gỡ</span></a></li>
<li><a href="https://truyenchu.top/mat-ngot-hon-nhan/chuong-2"><span class="chapter-text">Chương 2: Quấy rầy vị hôn thê</span></a></li>
</ul>
</div></div>
<div id="pagination"><ul class="pagination"><li class="active"><a href="#" data-page="1">1</a></li><li><a href="#" data-page="2">2</a></li></ul></div>
</div>
</body></html>
''';

  // AJAX trang 2 — JSON `list_chap` (50 chương kế tiếp).
  const ajaxPage2 =
      '{"list_chap":"<li><a href=\\"https://truyenchu.top/mat-ngot-hon-nhan/chuong-51\\"><span class=\\"chapter-text\\">Chương 51: Chương 51</span></a></li>","pagination":"<ul><li>2</li></ul>"}';

  const chapterPage = '''
<html><body>
<div id="chapter-big-container" class="container chapter">
<a class="truyen-title" href="https://truyenchu.top/mat-ngot-hon-nhan/">Mật Ngọt Hôn Nhân</a>
<h2><a class="chapter-title" href="https://truyenchu.top/mat-ngot-hon-nhan/chuong-1" title="Mật Ngọt Hôn Nhân - Chương 1: Xem mắt, lần đầu gặp gỡ"><span class="chapter-text"><span>Chương 1: Xem mắt, lần đầu gặp gỡ</span></span></a></h2>
<div class="chapter-nav" id="chapter-nav-top">
<a class="btn btn-success btn-chapter-nav" id="next_chap" href="https://truyenchu.top/mat-ngot-hon-nhan/chuong-2">Next</a>
</div>
<div id="chapter-c" class="chapter-c">
Ngày hè, ánh mặt trời thiêu đốt mặt đất.<br><br>Cô gái bước xuống xe.<br><br>Hết chương.
</div>
<div class="related-all-content container">Ở đây là đề xuất</div>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenChuTopBackend(
      site: kTruyenChuTopSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        const json = {'content-type': 'application/json; charset=utf-8'};
        if (req.method == 'POST') {
          expect(req.url.path, '/wp-admin/admin-ajax.php');
          expect(
            req.body,
            contains('action=tw_ajax&type=pagination&id=273&page=2'),
            reason: 'form AJAX phải đúng id post & số trang',
          );
          return http.Response(ajaxPage2, 200, headers: json);
        }
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path.endsWith('/chuong-1')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path.endsWith('/mat-ngot-hon-nhan')) {
          return http.Response(detailPage, 200, headers: html);
        }
        if (req.url.path == '/' || path.isEmpty) {
          return http.Response(homePage, 200, headers: html);
        }
        return http.Response(listPage, 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenchutop'));
  });

  test('browse reads home cards', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'mat-ngot-hon-nhan');
    expect(stories.first.name, 'Mật Ngọt Hôn Nhân');
  });

  test('category & search read row cards', () async {
    final cat = await backend.fetchStories(
      filter: StoryFilter(
        category: const Category(
          id: 'ngon-tinh',
          name: 'Ngôn Tình',
          slug: 'ngon-tinh',
        ),
      ),
    );
    expect(cat.first.id, 'mat-ngot-hon-nhan');
    expect(cat.first.author, contains('Cửu Mạch Ly'));
    expect(cat.first.latestIndex, 11);

    final s = await backend.searchStories('mat ngot');
    expect(s.first.name, 'Mật Ngọt Hôn Nhân');
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('mat-ngot-hon-nhan');
    expect(detail.name, contains('Mật Ngọt'));
    expect(detail.author, contains('Cửu Mạch Ly'));
    expect(detail.genres, contains('Ngôn Tình'));
    expect(detail.chapterCount, 11);
    expect(detail.synopsis, contains('câu chuyện'));

    // Trang 1 = danh sách inline.
    final page1 = await backend.fetchChapters(detail.id);
    expect(page1, isNotEmpty);
    expect(page1.first.index, 1);
    expect(page1.first.id, 'mat-ngot-hon-nhan/chuong-1');

    // Trang 2 = AJAX `list_chap`.
    final page2 = await backend.fetchChapters(detail.id, page: 2);
    expect(page2, isNotEmpty);
    expect(page2.first.index, 51);
    expect(page2.first.id, 'mat-ngot-hon-nhan/chuong-51');

    // Modal nhảy chương gộp inline + AJAX, không trùng.
    final select = await backend.fetchChapterSelectList(detail.id);
    final ids = select.map((e) => e.id).toSet();
    expect(select.length, ids.length, reason: 'không trùng chương');
    expect(select.first.number, 1);

    final content = await backend.fetchChapterContent(
      'mat-ngot-hon-nhan/chuong-1',
    );
    expect(content.bookId, 'mat-ngot-hon-nhan');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('ánh mặt trời'));
    expect(content.paragraphs, hasLength(3), reason: 'tách đúng theo <br>');
    expect(content.nextId, 'https://truyenchu.top/mat-ngot-hon-nhan/chuong-2');
  });
}
