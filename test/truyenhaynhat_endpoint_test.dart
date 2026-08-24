import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/madara/madara_backend.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Endpoint test cho nguồn **Truyện Hay Nhất** (`truyenhaynhat.com`, WordPress
/// theme Madara) — MockClient trả HTML theo khuôn đã khảo sát live:
/// - Đường thể loại `/theloai/{slug}/` (không gạch nối) và tác giả
///   `/tacgia/{slug}/` — khác khuôn Madara thường gặp.
/// - Danh sách: `div.page-item-detail` + `h3 > a` (title).
/// - Chi tiết: `.post-title h1`, `.summary_image`, `.author-content > a`,
///   `.genres-content > a`, `.summary-heading h5 Trạng thái`.
/// - Chương: POST `/{slug}/ajax/chapters/?t=1` trả `li.wp-manga-chapter`;
///   nội dung `.reading-content > p`.
void main() {
  late _Backend backend;
  final calls = <http.Request>[];

  const base = 'https://truyenhaynhat.com';
  const listHtml = '''
<div class="page-listing-item">
<div class="row row-eq-height">
<div class="page-item-detail">
<a href="$base/truyen/yeu-anh-lang-tham/" title="Yêu Anh Lặng Thầm"><img src="$base/wp-content/uploads/2025/10/9x16-175x238.png"></a>
<div class="post-title"><h3><a href="$base/truyen/yeu-anh-lang-tham/">Yêu Anh Lặng Thầm</a></h3></div>
</div>
<div class="page-item-detail">
<a href="$base/truyen/co-dau-bi-danh-trao/" title="Cô Dâu Bị Đánh Tráo"><img src="$base/wp-content/uploads/2025/10/cd.jpg"></a>
<div class="post-title"><h3><a href="$base/truyen/co-dau-bi-danh-trao/">Cô Dâu Bị Đánh Tráo</a></h3></div>
</div>
</div>
</div>
<div class="c-genres"><ul>
<li><a href="$base/theloai/co-dai/">Cổ Đại</a></li>
<li><a href="$base/theloai/hien-dai/">Hiện Đại</a></li>
</ul></div>
''';

  const detailHtml = '''
<div class="profile-manga">
<div class="summary_image"><a><img src="$base/wp-content/uploads/2025/10/9x16-175x238.png"></a></div>
<div class="post-title"><h1>Yêu Anh Lặng Thầm</h1></div>
<div class="author-content"><a href="$base/tacgia/tam-tam-nuong/">Tam Tam Nương</a></div>
<div class="genres-content"><a href="$base/theloai/hien-dai/">Hiện Đại</a> <a href="$base/theloai/ha-mon-the-gia/">Hào Môn Thế Gia</a></div>
<div class="post-content_item"><div class="summary-heading"><h5>Trạng thái</h5></div><div class="summary-content">Đang ra</div></div>
<div class="summary__content">[Hiện đại] Một mối tình sâu sắc giữa đêm khuya.</div>
</div>
''';

  const ajaxChapters = '''
<li class="wp-manga-chapter"><a href="$base/truyen/yeu-anh-lang-tham/chuong-134-nguoi-mau-nam/">Chương 134</a></li>
<li class="wp-manga-chapter"><a href="$base/truyen/yeu-anh-lang-tham/chuong-1-bao-vu-cuong-bon/">Chương 1</a></li>
''';

  const chapterHtml = '''
<title>Chương 134: Người mẫu nam - Yêu Anh Lặng Thầm | Truyện Hay Nhất</title>
<div class="reading-content">
<div class="text-left">
<p>Một triển lãm ảnh được tổ chức kín đáo tại thủ đô.</p>
<p>Thiếu Vi đang ở một quốc gia thuộc thế giới thứ ba để chụp ảnh.</p>
</div>
</div>
<div class="reading-content">
<h5 class="widget-title">Có thể bạn quan tâm</h5>
</div>
''';

  setUp(() {
    calls.clear();
    backend = _Backend(
      site: kTruyenHayNhatSite,
      client: MockClient((req) async {
        calls.add(req);
        final headers = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        if (req.method == 'POST' && path.endsWith('ajax/chapters/')) {
          return http.Response(ajaxChapters, 200, headers: headers);
        }
        if (path.startsWith('/theloai/')) {
          return http.Response(listHtml, 200, headers: headers);
        }
        if (path.contains('chuong-')) {
          return http.Response(chapterHtml, 200, headers: headers);
        }
        if (path.startsWith('/truyen/')) {
          // search hiện xuống đây? — search dùng '/' + query, còn truyện detail.
          return http.Response(detailHtml, 200, headers: headers);
        }
        if (path == '/') {
          if (req.url.queryParameters.containsKey('s')) {
            return http.Response(listHtml, 200, headers: headers);
          }
          return http.Response(listHtml, 200, headers: headers);
        }
        return http.Response('not found', 404, headers: headers);
      }),
    );
  });

  test('registered in source registry', () {
    expect(
      SourceRegistry.all.map((s) => s.id),
      contains('truyenhaynhat'),
    );
  });

  test('browse genre uses /theloai/ and reads cards', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'hien-dai', name: 'Hiện Đại', slug: 'hien-dai'),
      ),
    );
    expect(calls.first.url.path, '/theloai/hien-dai/');
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'yeu-anh-lang-tham');
    expect(stories.first.name, 'Yêu Anh Lặng Thầm');
    expect(stories.first.poster.url, isNotEmpty);
  });

  test('browse home uses \'\' page', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
  });

  test('categories parse /theloai/ (không gạch nối)', () async {
    final cats = await backend.fetchCategories();
    final names = cats.map((c) => c.name).toList();
    expect(names, contains('Cổ Đại'));
    expect(names, contains('Hiện Đại'));
  });

  test('detail -> ajax chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('yeu-anh-lang-tham');
    expect(detail.id, 'yeu-anh-lang-tham');
    expect(detail.name, 'Yêu Anh Lặng Thầm');
    expect(detail.author, 'Tam Tam Nương');
    expect(detail.statusName, 'Đang ra');
    expect(detail.genres, contains('Hiện Đại'));
    expect(detail.synopsis, contains('mối tình'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(
      chapters.first.id,
      'yeu-anh-lang-tham/chuong-1-bao-vu-cuong-bon',
    );

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('triển lãm ảnh'));
  });

  test('search hits //?s= with post_type=wp-manga', () async {
    final results = await backend.searchStories('yeu anh lang');
    final q = calls.first.url.queryParameters;
    expect(q['s'], 'yeu anh lang');
    expect(q['post_type'], 'wp-manga');
    expect(results, isNotEmpty);
  });
}

/// Backend riêng chỉ để test — đè [MadaraBackend.logName], tương tự source.
class _Backend extends MadaraBackend {
  _Backend({required super.site, super.client});
}
