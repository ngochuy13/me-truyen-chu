import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/idtruyen/idtruyen_backend.dart';
import 'package:metruyen_moi/services/sources/idtruyen/idtruyen_site.dart';

/// Endpoint test cho nguồn **IDTruyen** (`idtruyen.com`) — MockClient trả HTML
/// SSR của WordPress:
/// - Danh sách: `<div class="comic-item clearfix">` với `img[data-src]`
///   (URL chứa `&amp;`), `h3.name a[title]`, `span.author > span`, chấm
///   `label-full`.
/// - Detail: `<h1 itemprop="name">`, khối `.info` (`Tác giả:`/`Thể loại:`/
///   `Trạng thái:`/`Lượt xem:`), mô tả `<div itemprop="about">`.
/// - Chương: bảng `.list-chapter table.borderless` — cột STT là số, `<a>` trỏ
///   trang chương (dạng `{slug}-chuong-{n}-...` hoặc `chuong-{n}-...`).
/// - Nội dung: div `#chapter-c` bọc các `<p>`.
void main() {
  late IdtruyenBackend backend;
  final calls = <http.Request>[];

  const cover =
      'https://idtruyen.com/wp-content/themes/idtruyen/timthumb.php?src=https://static.truyenfull.vision/cover/de-ba.jpg&amp;h=80&amp;w=180&amp;q=100';
  const listHtml =
      '''
<html><head><title>Truyện mới cập nhật | IDTruyen</title></head>
<body>
<div class="section-content">
<div class="comic-item clearfix"><div class="media-left">
<a href="https://idtruyen.com/de-ba/"><img class="image" data-src="$cover" alt="Đế Bá"></a></div>
<div class="media-body"><h3 class="name">
<a href="https://idtruyen.com/de-ba/" title="Đế Bá">Đế Bá</a>
<span class="label-title label-full"></span></h3>
<span class="author"><i class="glyphicon glyphicon-pencil"></i><span>Nhĩ Căn</span></span></div>
</div>
<div class="comic-item clearfix"><div class="media-body"><h3 class="name">
<a href="https://idtruyen.com/te-vu/" title="Tế Vũ">Tế Vũ</a></h3></div>
</div>
</div>
<div class="nav-pagination"></div>
</div>
<aside class="sidebar"><section class="section section-category">
<div class="category-item"><a href="https://idtruyen.com/the-loai/huyen-huyen/">Huyền Huyễn</a></div>
<div class="category-item"><a href="https://idtruyen.com/the-loai/tien-hiep/">Tiên Hiệp</a></div>
</section></aside>
</body></html>
''';

  const detailHtml = '''
<html><head><title>Đế Bá | IDTruyen</title></head>
<body>
<div class="info"><div><h3>Tác giả:</h3>Nhĩ Căn</div>
<div><h3>Thể loại:</h3><a href="https://idtruyen.com/the-loai/huyen-huyen/" title="Huyền Huyễn">Huyền Huyễn</a></div>
<div><h3>Trạng thái:</h3><span class="text-primary">Hoàn thành</span></div>
<div><h3>Lượt xem:</h3>349,740</div></div>
<h1 itemprop="name" class="title">Đế Bá</h1>
<div itemprop="about" class="desc-text">Ngàn vạn năm trước, Lý Thất Dạ trồng xuống một cây Thúy Trúc.</div>
<div class="list-chapter clearfix"><table class="table borderless">
<thead><tr><th>STT</th><th>Chương</th><th>Cập nhật</th></tr></thead>
<tbody>
<tr><td>1</td><td><a href="https://idtruyen.com/de-ba/de-ba-chuong-1-tam-quy-gia-1/">Đế Bá : Chương 1: Tam Quỷ Gia (1)</a></td><td>01/01/2026</td></tr>
<tr><td>2</td><td><a href="https://idtruyen.com/de-ba/de-ba-chuong-2-tam-quy-gia-2/">Đế Bá : Chương 2: Tam Quỷ Gia (2)</a></td><td>01/01/2026</td></tr>
<tr><td>3</td><td><a href="https://idtruyen.com/de-ba/chuong-3-tay-nhan-co-phai-1/">Đế Bá : Chương 3: Tẩy Nhan Cổ Phái (1)</a></td><td>01/01/2026</td></tr>
</tbody></table></div>
</body></html>
''';

  const chapterHtml = '''
<html><head><title>Đế Bá : Chương 1: Tam Quỷ Gia (1) | IDTruyen</title></head>
<body>
<div class="chapter-nav"><a href="" class="btn btn-success btn-prev disabled">Chương trước</a>
<a href="https://idtruyen.com/de-ba/de-ba-chuong-2-tam-quy-gia-2/" class="btn btn-success btn-next">Chương tiếp</a></div>
<div class="chapter-content text-left" id="chapter-content">
<div id="chapter-c" itemprop="articleBody"><p>Lý Thất Dạ trèo lên trên núi, gió ban đêm thổi vừa mạnh vừa lạnh.</p><p>Mặt trời lặn, bóng đêm bao trùm đại địa.</p></div>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = IdtruyenBackend(
      site: kIdtruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (path == '/' || path.isEmpty) {
          if (req.url.queryParameters.containsKey('s')) {
            return http.Response(listHtml, 200, headers: html);
          }
          return http.Response(listHtml, 200, headers: html);
        }
        if (path.startsWith('/the-loai/') ||
            path.startsWith('/truyen-moi-cap-nhat') ||
            path.startsWith('/truyen-hot') ||
            path.startsWith('/truyen-hoan-thanh')) {
          return http.Response(listHtml, 200, headers: html);
        }
        // Slug chương dạng `de-ba/de-ba-chuong-1-...` (nối bằng gạch, không
        // phải `/chuong-`) — kiểm tra chuỗi `chuong-` thay vì dấu `/`.
        if (path.contains('chuong-')) {
          return http.Response(chapterHtml, 200, headers: html);
        }
        if (path.startsWith('/')) {
          return http.Response(detailHtml, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('categories parsed from sidebar', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    expect(cats.map((c) => c.name), contains('Huyền Huyễn'));
  });

  test('browse uses sort list path', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(calls.first.url.path, '/truyen-moi-cap-nhat');
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'de-ba');
  });

  test('browse -> detail -> chapters -> content', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'de-ba');
    expect(stories.first.name, 'Đế Bá');
    expect(stories.first.author, 'Nhĩ Căn');
    expect(stories.first.statusName, 'Hoàn thành');

    final detail = await backend.fetchStoryDetail(stories.first.id);
    expect(detail.author, 'Nhĩ Căn');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.genres, contains('Huyền Huyễn'));
    expect(detail.viewCount, greaterThan(0));
    expect(detail.synopsis, contains('Lý Thất Dạ'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(chapters.first.id, 'de-ba/de-ba-chuong-1-tam-quy-gia-1');
    expect(chapters[2].id, 'de-ba/chuong-3-tay-nhan-co-phai-1');

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Lý Thất Dạ trèo lên'));
  });

  test('search hits homepage with ?s=', () async {
    final results = await backend.searchStories('de ba');
    expect(calls.first.url.path, '/');
    expect(calls.first.url.queryParameters['s'], 'de ba');
    expect(results, isNotEmpty);
    expect(results.first.id, 'de-ba');
  });
}
