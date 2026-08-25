import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenkimdung/truyenkimdung_backend.dart';
import 'package:metruyen_moi/services/sources/truyenkimdung/truyenkimdung_site.dart';

/// Endpoint test cho nguồn **Truyện Kim Dung** (`truyenkimdung.net`) —
/// MockClient trả HTML theo khuôn đã khảo sát live:
/// - Danh sách: `a.story-card` (ảnh bìa `img`, tên `h2`, pill trạng thái).
/// - Chi tiết: `h1.story-title`, `.meta .pill`, `.story-description`,
///   mục lục `li > a href=".../hoi-{n}-{slug}"` + `<strong>` tên chương.
/// - Nội dung: `div.reader-content > p`.
void main() {
  late TruyenKimDungBackend backend;
  final calls = <http.Request>[];

  const cover =
      'https://truyenkimdung.net/public/uploads/covers/1777047221936-338ae3a2744c4.png';

  const listPage =
      '''
<div class="story-grid">
<a class="story-card" href="/truyen/tieu-ngao-giang-ho-ban-tan-tu-moi-nhat">
<div class="cover">
<div class="cover-tags"><span>Tân tu</span><span>40 chương</span></div>
<img src="$cover" alt="Tiếu Ngạo Giang Hồ - Bản Tân Tu (Mới nhất)">
</div>
<h2>Tiếu Ngạo Giang Hồ - Bản Tân Tu (Mới nhất)</h2>
<div class="meta"><span>16.383 lượt đọc</span> <span class="pill">Hoàn thành</span></div>
</a>
<a class="story-card" href="/truyen/anh-hung-xa-dieu-ban-tan-tu-moi-nhat">
<div class="cover"><div class="cover-tags"><span>Tân tu</span><span>40 chương</span></div>
<img src="$cover" alt="Anh Hùng Xạ Điêu - Bản Tân Tu (mới nhất)"></div>
<h2>Anh Hùng Xạ Điêu - Bản Tân Tu (mới nhất)</h2>
<div class="meta"><span>10.608 lượt đọc</span> <span class="pill">Đang ra</span></div>
</a>
</div>
''';

  const detailPage = '''
<html><head><title>Anh Hùng Xạ Điêu</title></head>
<body>
<nav class="breadcrumb"><a href="/">Trang chủ</a><span>/</span><span>Anh Hùng Xạ Điêu - Bản Tân Tu (mới nhất)</span></nav>
<h1 class="story-title">Anh Hùng Xạ Điêu - Bản Tân Tu (mới nhất)</h1>
<div class="meta">
<span class="pill">Hoàn thành</span>
<span class="pill">Tân tu</span>
<span class="pill">40 chương</span>
</div>
<p class="story-description">Anh hùng xạ điêu - Xạ điêu anh hùng truyện (bản tân tu) dựa trên nguyên tác được Kim Dung chỉnh sửa lần cuối cùng.</p>
<section class="chapter-panel">
<h2>Mục lục chương</h2>
<ul class="chapter-items chapter-items-list">
<li><a href="/truyen/anh-hung-xa-dieu-ban-tan-tu-moi-nhat/hoi-1-tai-hoa-bat-ngo" data-chapter-link><span>Hồi 1</span><strong>Tai Họa Bất Ngờ</strong></a></li>
<li><a href="/truyen/anh-hung-xa-dieu-ban-tan-tu-moi-nhat/hoi-2-giang-nam-that-quai" data-chapter-link><span>Hồi 2</span><strong>Giang Nam Thất Quái</strong></a></li>
</ul>
</section>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Hồi 1: Tai Họa Bất Ngờ</title></head>
<body>
<main>
<div class="reader-header">
<div class="reader-kicker">Anh Hùng Xạ Điêu - Bản Tân Tu (mới nhất)</div>
<h1 class="chapter-title">Hồi 1 : Tai Họa Bất Ngờ</h1>
</div>
<div class="reader-content" id="reader-content">
<p>Nước sông Tiền Đường mênh mông vô bờ bến, ngày đêm không ngừng chảy hai dòng từ Chiết Tây.</p>
<p>Dưới gốc hai cây tùng lớn có một nhóm thôn dân vây quanh nghe một ông lão kể chuyện.</p>
<p>-&#8220;Đào non vô chủ tự ra hoa.</p>
</div>
<div class="reader-footer"></div>
</main>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenKimDungBackend(
      site: kTruyenKimDungSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path.startsWith(
          '/truyen/anh-hung-xa-dieu-ban-tan-tu-moi-nhat/hoi-1-tai-hoa-bat-ngo',
        )) {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path == '/truyen/anh-hung-xa-dieu-ban-tan-tu-moi-nhat') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/' || path == '') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenkimdung'));
  });

  test('browse home reads story cards (id = slug)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'tieu-ngao-giang-ho-ban-tan-tu-moi-nhat');
    expect(stories.first.name, 'Tiếu Ngạo Giang Hồ - Bản Tân Tu (Mới nhất)');
    expect(stories.first.poster.url, isNotEmpty);
    expect(stories.first.statusName, 'Hoàn thành');

    final p2 = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
      page: 2,
    );
    expect(p2, isEmpty, reason: 'site không phân trang truyện');
  });

  test('browse beyond page 1 is empty (no paging)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories.length, 2);
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail(
      'anh-hung-xa-dieu-ban-tan-tu-moi-nhat',
    );
    expect(detail.name, contains('Anh Hùng Xạ Điêu'));
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.synopsis, contains('Kim Dung'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(chapters.first.name, 'Tai Họa Bất Ngờ');
    expect(
      chapters.first.id,
      'anh-hung-xa-dieu-ban-tan-tu-moi-nhat/hoi-1-tai-hoa-bat-ngo',
    );

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.bookId, 'anh-hung-xa-dieu-ban-tan-tu-moi-nhat');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Nước sông Tiền Đường'));
    expect(
      content.paragraphs,
      isNot(contains(contains('reader'))),
      reason: 'không nuốt phần footnote/boilerplate',
    );
  });
}
