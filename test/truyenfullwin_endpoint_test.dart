import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_site.dart';

/// Endpoint test cho nguồn **Truyện Full Win** (`truyenfull.win`) — clone cùng
/// mã nguồn truyenfull (SSR thuần), MockClient trả HTML theo khuôn `schema.org/Book`:
/// - Danh sách `/danh-sach/truyen-moi/`: `div.row[itemtype=Book]` (tên `h3[itemprop=name]`).
/// - Chi tiết `/{slug}/`: tác giả `Tác giả:`, mục lục `#list-chapter li > a`.
/// - Nội dung `/{slug}/chuong-{n}/`: `#chapter-c > p`.
void main() {
  late TruyenFullBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="row" itemscope itemtype="https://schema.org/Book">
<div class="col-xs-7">
<div><h3 class="truyen-title" itemprop="name">
<a href="https://truyenfull.win/am-thanh-tu-trai-tim/" title="Âm Thanh Từ Trái Tim" itemprop="url">Âm Thanh Từ Trái Tim</a></h3>
<span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span> Mạn Mạn</span>
</div></div>
<div class="col-xs-2"><a href="https://truyenfull.win/am-thanh-tu-trai-tim/chuong-23/" title="... Chương 23">23</a></div>
</div>
<div class="row" itemscope itemtype="https://schema.org/Book">
<div class="col-xs-7">
<div><h3 class="truyen-title" itemprop="name">
<a href="https://truyenfull.win/bi-mat-trong-rung/" title="Bí Mật Trong Rừng" itemprop="url">Bí Mật Trong Rừng</a></h3>
</div></div>
</div>
''';

  const detailPage = '''
<html><body>
<h1>Âm Thanh Từ Trái Tim</h1>
<div class="info"><div><h3>Tác giả:</h3><a itemprop="author" href="https://truyenfull.win/tac-gia/man-mantruyen-full/" title="Mạn Mạn">Mạn Mạn</a></div>
<div><h3>Trạng thái:</h3><span class="text-success">Full</span></div>
<div><a href="https://truyenfull.win/the-loai/ngon-tinh/">Ngôn Tình</a></div></div>
<div class="desc-text"><p>Tóm tắt câu chuyện âm thanh từ trái tim.</p></div>
<div id="list-chapter">
<ul class="list-chapter">
<li><a href="https://truyenfull.win/am-thanh-tu-trai-tim/chuong-1/" title="Âm Thanh Từ Trái Tim - Chương 1">Chương 1</a></li>
<li><a href="https://truyenfull.win/am-thanh-tu-trai-tim/chuong-2/" title="Âm Thanh Từ Trái Tim - Chương 2">Chương 2</a></li>
</ul>
</div>
</body></html>
''';

  const chapterPage = '''
<html><body>
<div id="chapter-c" class="chapter-c" itemprop="articleBody">
<strong>[Đọc truyện miễn phí tại <a href="https://truyenfull.win/">truyenfull.win</a>]</strong>
<p>Khi ánh trăng sáng rực rỡ chiếu xuống thành phố Lumina, Thiên Ân và Vĩnh Hòa đứng bên nhau.</p>
<p>Gần bờ sông Tô Lịch, gió đêm lồng lộng thổi.</p>
</div>
<div class="recommend-book">Truyện liên quan</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenFullBackend(
      site: kTruyenFullWinSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path.endsWith('/chuong-1')) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path.endsWith('/am-thanh-tu-trai-tim')) {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path.endsWith('/danh-sach/truyen-moi') ||
            path == '/danh-sach' ||
            path == '') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenfullwin'));
  });

  test('browse reads story cards (id = slug)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'am-thanh-tu-trai-tim');
    expect(stories.first.name, 'Âm Thanh Từ Trái Tim');
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('am-thanh-tu-trai-tim');
    expect(detail.name, contains('Âm Thanh'));
    expect(detail.author, contains('Mạn Mạn'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(chapters.first.name, 'Chương 1');

    final content = await backend.fetchChapterContent(
      'am-thanh-tu-trai-tim/chuong-1',
    );
    expect(content.bookId, 'am-thanh-tu-trai-tim');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Lumina'));
    expect(
      content.paragraphs,
      isNot(contains(contains('Đọc truyện miễn phí'))),
      reason: 'không nuốt dòng khuyến mãi đầu bài',
    );
  });
}
