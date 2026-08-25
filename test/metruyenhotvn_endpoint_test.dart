import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyenhotvn/metruyenhotvn_backend.dart';
import 'package:metruyen_moi/services/sources/metruyenhotvn/metruyenhotvn_site.dart';

void main() {
  late MetruyenHotVNBackend backend;
  final calls = <Uri>[];

  // Một dòng bảng `<tr>` của trang /danh-sach hoặc /the-loai.
  const rowHtml = '''
<table>
<tr>
  <td class="image "><a href="/vuong-tu-xuong-nui-vo-dich-thien-ha/"
        title="Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)">
    <img class="image-book lazyload" data-src="https://img.metruyenhotvn.com/images/a.jpg"></a></td>
  <td class=info>
    <div class="chap mobile"><a href="/vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-2509/" title="Chương 2509"><i>Xem chương</i> C.2509</a></div>
    <h3 class=rv-home-a-title><a href="/vuong-tu-xuong-nui-vo-dich-thien-ha/"
         title="Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)">Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)</a></h3>
    <div class=meta><div class=rate>8.5/10</div></div>
    <p>Trạng thái: Đang ra</p>
    <p>Tác giả: <span itemprop=author class=rv-sr-a> Ma Mị Hồng Trần</span></p>
    <p>Thể loại:
      <a itemprop=genre class=rv-sr-a href="/the-loai/do-thi/" title="Đô Thị">Đô Thị</a>
      , <a itemprop=genre class=rv-sr-a href="/the-loai/ngon-tinh/" title="Ngôn Tình">Ngôn Tình</a>
    </p>
  </td>
  <td class="chap pc"><a href="/vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-2509/" title="Chương 2509">Chương 2509</a></td>
</tr>
</table>
''';

  // Chi tiết: h1 title + author + genres + status + synopsis.
  const detailHtml = '''
<html><head><title>Vương Tử Xuống Núi, Vô Địch Thiên Hạ | MetruyenHotVN</title></head>
<body>
<div class=content1>
  <h1 class=title><a href="">Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)</a></h1>
  <img class="image-book lazyload" data-src="https://img.metruyenhotvn.com/images/d.jpg">
  <div class=info>
    <p>Tác giả: <span itemprop="author" class="rv-sr-a" title="Lâm Phong"> Lâm Phong</span></p>
    <p>Thể loại: <span itemprop=genre class=rv-sr-a title="Huyền Huyễn">Huyền Huyễn</span></p>
    <p>Trạng thái: <span class=status>Hoàn thành</span></p>
  </div>
  <p>Thông tin chi tiết:</p>
  <p>Một câu chuyện dài về sự vô địch thiên hạ.</p>
</div>
</body></html>
''';

  // Nội dung chương: khối chapter-c (entity HTML).
  const contentHtml = '''
<html><head><title>Chương 1</title></head>
<body>
<div class="book-list full-story content" style="padding: 0;">
  <div class="book-list full-story content chapter-c" style="padding: 0 15px;">
    <p>&ldquo;Hứa Phong! V&igrave; sao?&rdquo;</p><p>Anh hận t&ocirc;i sao?</p>
  </div>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = MetruyenHotVNBackend(
      site: kMetruyenHotVNSite,
      client: MockClient((req) async {
        calls.add(req.url);
        if (req.url.path.contains('/ajax/list-chapter')) {
          // endpoint trả toàn bộ chương trong <select>, sắp tăng dần
          return http.Response(
            jsonEncode({
              'status': 200,
              'html': '''
<select onchange="if (this.value) window.location.href=this.value">
  <option selected value="/vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-1/">1</option>
  <option value="/vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-2/">2</option>
  <option value="/vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-3/">3</option>
</select>''',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/vuong-tu-xuong-nui-vo-dich-thien-ha') {
          return http.Response(
            detailHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/chuong-')) {
          return http.Response(
            contentHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/tim-truyen')) {
          // kết quả tìm kiếm dùng thẻ lưới book-item
          return http.Response(
            '<div class="grid-items"><div class="row row-custom">'
            '<div class="col-xs-4 col-md-2 full">'
            '<a href="/ken-hau-tuong-sinh/" title="Kén Hậu Tướng Sinh - Vô Danh (FULL)">'
            '<img class="image-book" data-src="https://img.metruyenhotvn.com/images/k.jpg"></a>'
            '<a href="/ken-hau-tuong-sinh/" title="Kén Hậu Tướng Sinh - Vô Danh (FULL)">'
            '<h3><div class=name-book>Kén Hậu Tướng Sinh</div></h3></a></div>'
            '</div></div>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response(
          rowHtml,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  String path() => calls.last.path;

  test('danh sách: thoát nguồn đúng sort + thể loại theo slug', () async {
    await backend.fetchStories(filter: const StoryFilter());
    expect(path(), '/danh-sach/truyen-moi-cap-nhat');
    expect(calls.last.queryParameters, isEmpty);

    calls.clear();
    await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.mostRead),
      page: 2,
    );
    expect(path(), '/danh-sach/truyen-hot');
    expect(calls.last.queryParameters, {'page': '2'});

    calls.clear();
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'do-thi', name: 'Đô Thị', slug: ''),
      ),
    );
    expect(path(), '/the-loai/do-thi');

    // Mọi sort khai trong capabilities phải có path thật.
    for (final sort in kMetruyenHotVNSource.capabilities.sorts) {
      expect(kMetruyenHotVNSite.sortPath(sort), isNotEmpty, reason: sort.name);
    }
  });

  test('parse đúng từng trường của dòng bảng', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(1));
    final s = stories.first;
    expect(s.id, 'vuong-tu-xuong-nui-vo-dich-thien-ha');
    expect(s.name, 'Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)');
    expect(s.author, 'Ma Mị Hồng Trần');
    expect(s.statusName, 'Đang ra');
    expect(s.latestIndex, 2509);
    expect(s.genres, ['Đô Thị', 'Ngôn Tình']);
    expect(s.poster.url, 'https://img.metruyenhotvn.com/images/a.jpg');
  });

  test('tìm kiếm -> /tim-truyen?q=..., parse thẻ lưới', () async {
    final stories = await backend.searchStories('kén hậu', page: 2);
    expect(path(), '/tim-truyen');
    expect(calls.last.queryParameters, {'q': 'kén hậu', 'page': '2'});
    expect(stories, hasLength(1));
    expect(stories.first.id, 'ken-hau-tuong-sinh');
    expect(stories.first.name, 'Kén Hậu Tướng Sinh');
    expect(stories.first.statusName, 'Hoàn thành'); // class "full"
    expect(
      stories.first.poster.url,
      'https://img.metruyenhotvn.com/images/k.jpg',
    );
  });

  test('từ khoá rỗng -> không gọi mạng', () async {
    expect(await backend.searchStories('   '), isEmpty);
    expect(calls, isEmpty);
  });

  test('chi tiết: tên, tác giả, synopsis, trạng thái', () async {
    final story = await backend.fetchStoryDetail(
      'vuong-tu-xuong-nui-vo-dich-thien-ha',
    );
    expect(
      story.name,
      'Vương Tử Xuống Núi, Vô Địch Thiên Hạ - Lâm Phong (FULL)',
    );
    expect(story.author, 'Lâm Phong');
    expect(story.synopsis, 'Một câu chuyện dài về sự vô địch thiên hạ.');
    expect(story.statusName, 'Hoàn thành');
    expect(story.genres, ['Huyền Huyễn']);
  });

  test('danh sách chương qua ajax, id thành {slug}/chuong-{n}', () async {
    final chapters = await backend.fetchChapters(
      'vuong-tu-xuong-nui-vo-dich-thien-ha',
    );
    expect(path(), '/ajax/list-chapter');
    expect(calls.last.queryParameters, {
      'story': 'vuong-tu-xuong-nui-vo-dich-thien-ha',
      'chapter': '1',
    });
    expect(chapters.map((c) => c.index).toList(), [1, 2, 3]);
    expect(chapters.first.id, 'vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-1');
    expect(chapters.first.name, 'Chương 1');
  });

  test('nội dung chương giải mã entity HTML', () async {
    final c = await backend.fetchChapterContent(
      'vuong-tu-xuong-nui-vo-dich-thien-ha/chuong-1',
    );
    expect(c.bookId, 'vuong-tu-xuong-nui-vo-dich-thien-ha');
    expect(c.paragraphs, ['“Hứa Phong! Vì sao?”', 'Anh hận tôi sao?']);
  });

  test('nguồn đọc chay: không tài khoản, không BXH, không đồng bộ', () async {
    await expectLater(
      backend.login('a@b.c', 'x'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(await backend.fetchRanking(type: LeaderboardType.overall), isEmpty);
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('a'), isNull);
    expect(await backend.fetchStoriesByAuthor('x'), isEmpty);
    expect(calls, isEmpty);
  });
}
