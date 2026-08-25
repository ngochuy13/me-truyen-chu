import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenyy/truyenyy_backend.dart';
import 'package:metruyen_moi/services/sources/truyenyy/truyenyy_site.dart';

/// Endpoint test cho nguồn **Truyện YY** (`truyenyy.mobi`) — WordPress SSR:
/// - Danh sách `/the-loai-khac/truyen-moi-cap-nhat/`: `div.row[itemscope]`, tựa
///   `h3.truyen-title` (không có `itemtype=Book`).
/// - Chi tiết `/tieu-thuyet/{slug}/`: `itemprop=author`, `#list-chapter`.
/// - Nội dung `/{slug}/{id}/`: `#chapter-c > p`, nav `#prev_chap/#next_chap`.
void main() {
  late TruyenYyBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="list list-truyen col-xs-12">
<div class="row" itemscope>
<div class="col-xs-3"><div><img src="https://cdn.truyenyy.mobi/images/dam-my/abc.png" title="Mật Ngọt Hôn Nhân" class="cover"/></div></div>
<div class="col-xs-9"><div>
<span class="glyphicon glyphicon-book"></span>
<h3 class="truyen-title" itemprop="name"><a href="https://truyenyy.mobi/tieu-thuyet/mat-ngot-hon-nhan/" title="Mật Ngọt Hôn Nhân" itemprop="url">Mật Ngọt Hôn Nhân</a></h3>
<span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span><a href="https://truyenyy.mobi/tac-gia/cuu-mach-ly/">Cửu Mạch Ly</a></span>
<div class="latest-chapter"><span>Chương mới nhất:</span><a href="https://truyenyy.mobi/mat-ngot-hon-nhan/187904/" title="Chương 11"><span class="chapter-text"></span>Chương 11</a></div>
</div></div></div>
<div class="row" itemscope>
<div class="col-xs-9"><div>
<h3 class="truyen-title" itemprop="name"><a href="https://truyenyy.mobi/tieu-thuyet/chiec-hop-anh-trang/" title="Chiếc Hộp Ánh Trang" itemprop="url">Chiếc Hộp Ánh Trăng</a></h3>
</div></div></div>
</div>
''';

  const detailPage = '''
<html><body>
<h1><a class="truyen-title" href="https://truyenyy.mobi/tieu-thuyet/mat-ngot-hon-nhan/" title="Mật Ngọt Hôn Nhân">Mật Ngọt Hôn Nhân</a></h1>
<div class="info">
<div itemprop="author" itemscope><h3><span class="glyphicon glyphicon-user"></span> Tác giả:</h3><a href="https://truyenyy.mobi/tac-gia/cuu-mach-ly/" title=""><span itemprop="name">Cửu Mạch Ly</span></a></div>
<div><h3>Thể loại:</h3><a itemprop="genre" class="rv-sr-a" href="https://truyenyy.mobi/tag/ngon-tinh/" title="Ngôn Tình">Ngôn Tình</a></div>
<div><h3>Trạng thái:</h3><span class="text-success">Hoàn thành</span></div>
<div><h3>Độ dài:</h3><span class="source"><span id="totalChapter">11</span> chương</span></div>
</div>
<div class="desc-text"><p>Tóm tắt câu chuyện mật ngọt hôn nhân.</p></div>
<div id="list-chapter">
<ul class="list-chapter">
<li><a href="https://truyenyy.mobi/mat-ngot-hon-nhan/187874/" title="Chương 1: Xem mắt, lần đầu gặp gỡ">Chương 1: Xem mắt, lần đầu gặp gỡ</a></li>
<li><a href="https://truyenyy.mobi/mat-ngot-hon-nhan/187877/" title="Chương 2: Quấy rầy vị hôn thê">Chương 2</a></li>
<li><a href="https://truyenyy.mobi/mat-ngot-hon-nhan/187904/" title="Chương 11: Chuyện cũ ba năm trước">Chương 11</a></li>
</ul>
</div>
</body></html>
''';

  const chapterPage = '''
<html><head><meta property="og:title" content="Chương 1: Xem mắt, lần đầu gặp gỡ"/></head>
<body>
<div id="chapter-c" class="chapter-c" itemprop="articleBody">
<div class="visible-md visible-lg ads-responsive incontent-ad" id="ads-chapter-pc-top"></div>
<p>Ngày hè, ánh mặt trời thiêu đốt mặt đất.</p>
<p>Phía trước một nhà hàng cơm Tây, một cô gái bước xuống xe buýt.</p>
<div id="chapter-append"></div>
</div>
<div class="chapter-nav" id="chapter-nav-bot">
<a class="btn btn-success btn-chapter-nav disabled" href="#" id="prev_chap">Chương trước</a>
<a class="btn btn-success btn-chapter-nav" href="https://truyenyy.mobi/mat-ngot-hon-nhan/187877/" id="next_chap">Chương sau</a>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenYyBackend(
      site: kTruyenYySite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path.endsWith('/mat-ngot-hon-nhan/187874')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path.endsWith('/mat-ngot-hon-nhan')) {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path.contains('tieu-thuyet') ||
            path.contains('mat-ngot-hon-nhan')) {
          return http.Response(detailPage, 200, headers: html);
        }
        // Trang danh sách / tag / tìm kiếm đều dùng khuôn `.row itemscope`.
        return http.Response(listPage, 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenyy'));
  });

  test('browse reads story cards', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'mat-ngot-hon-nhan');
    expect(stories.first.name, 'Mật Ngọt Hôn Nhân');
    expect(stories.first.author, contains('Cửu Mạch Ly'));
    expect(stories.first.latestIndex, 11);
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('mat-ngot-hon-nhan');
    expect(detail.name, contains('Mật Ngọt'));
    expect(detail.author, contains('Cửu Mạch Ly'));
    expect(detail.genres, contains('Ngôn Tình'));
    expect(detail.chapterCount, 11);

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(chapters.first.name, contains('Chương 1'));

    final content = await backend.fetchChapterContent(
      'mat-ngot-hon-nhan/187874',
    );
    expect(content.bookId, 'mat-ngot-hon-nhan');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('ánh mặt trời'));
    expect(content.nextId, 'https://truyenyy.mobi/mat-ngot-hon-nhan/187877/');
    expect(
      content.paragraphs,
      isNot(contains(contains('ads-responsive'))),
      reason: 'không nuốt khối quảng cáo',
    );
  });
}
