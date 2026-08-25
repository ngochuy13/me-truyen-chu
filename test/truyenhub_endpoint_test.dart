import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenhub/truyenhub_backend.dart';
import 'package:metruyen_moi/services/sources/truyenhub/truyenhub_site.dart';

/// Endpoint test cho nguồn **TruyenHub** (`truyenhub.net`) — Laravel SSR.
/// Fixture bám sát markup thật (đã cào 2026-08): lướt = `/danh-sach`,
/// danh mục = `/the-loai`, trạng thái là badge thứ 2 trong thẻ.
void main() {
  late TruyenHubBackend backend;

  // `/danh-sach`: 2 thẻ `novel-list-card`, mỗi thẻ khác màu badge — bìa
  // `googleusercontent` ở thẻ 1, `static.truyenfull.live` ở thẻ 2. `src` đứng
  // trước `class` như markup thật.
  const listPage = '''
<html><body>
<div class="row g-3">
  <div class="col-12 col-md-6">
    <div class="d-flex gap-3 bg-white rounded-3 shadow-sm p-2 h-100 border border-light-subtle novel-list-card align-items-center">
      <a href="https://truyenhub.net/truyen/van-co-chi-ton" class="flex-shrink-0">
        <img src="https://lh3.googleusercontent.com/pw/ABLVV846yghmUGtop_vid" alt="Bìa truyện Vạn Cổ Chí Tôn" class="rounded-3 shadow-sm novel-list-img" style="width: 90px; height: 120px;">
      </a>
      <div class="flex-grow-1 min-w-0">
        <a href="https://truyenhub.net/truyen/van-co-chi-ton" class="fw-bold text-dark text-decoration-none h6 mb-1 d-block text-truncate" title="Vạn Cổ Chí Tôn">Vạn Cổ Chí Tôn</a>
        <div class="mb-1 small text-muted text-truncate"><a href="/truyen-tac-gia/thai-nhat-sinh-thuy-2" class="text-info text-decoration-none">Thái Nhất Sinh Thủy</a></div>
        <div class="d-flex gap-2 flex-wrap small mt-1">
          <span class="badge bg-info text-dark">3764 chương</span>
          <span class="badge bg-success">Full</span>
          <span class="badge bg-light text-dark">Huyền Huyễn</span>
        </div>
      </div>
    </div>
  </div>
  <div class="col-12 col-md-6">
    <div class="d-flex gap-3 bg-white rounded-3 shadow-sm p-2 h-100 border border-light-subtle novel-list-card align-items-center">
      <a href="https://truyenhub.net/truyen/livestream-doan-menh-qua-chuan-quoc-gia-moi-ta-roi-nui" class="flex-shrink-0">
        <img src="https://static.truyenfull.live/cover/o/abc/livestream-doan-menh.jpg" alt="Bìa" class="rounded-3 shadow-sm novel-list-img">
      </a>
      <div class="flex-grow-1 min-w-0">
        <a href="https://truyenhub.net/truyen/livestream-doan-menh-qua-chuan-quoc-gia-moi-ta-roi-nui" class="fw-bold text-dark text-decoration-none h6 mb-1 d-block text-truncate" title="Livestream Đoán Mệnh">Livestream Đoán Mệnh</a>
        <div class="mb-1 small text-muted text-truncate"><a href="/truyen-tac-gia/cuu-chuc-14" class="text-info text-decoration-none">Cửu Chúc</a></div>
        <div class="d-flex gap-2 flex-wrap small mt-1">
          <span class="badge bg-warning text-dark">1380 chương</span>
          <span class="badge bg-secondary">Đang ra</span>
        </div>
      </div>
    </div>
  </div>
</div>
</body></html>
''';

  // `/huyen-huyen`: cùng cấu trúc thẻ, truyện khác.
  const catPage = '''
<html><body>
<div class="row g-3">
  <div class="col-12 col-md-6">
    <div class="d-flex gap-3 bg-white rounded-3 shadow-sm p-2 h-100 border border-light-subtle novel-list-card align-items-center">
      <a href="https://truyenhub.net/truyen/dao-quan-rach-nat-hom-nay-cung-chua-dong-cua" class="flex-shrink-0">
        <img src="https://lh3.googleusercontent.com/d/vid" alt="Bìa" class="rounded-3 shadow-sm novel-list-img">
      </a>
      <div class="flex-grow-1 min-w-0">
        <a href="https://truyenhub.net/truyen/dao-quan-rach-nat-hom-nay-cung-chua-dong-cua" class="fw-bold text-dark text-decoration-none h6 mb-1 d-block text-truncate" title="Đạo Quán Rách Nát Hôm Nay Cũng Chưa Đóng Cửa">Đạo Quán Rách Nát Hôm Nay Cũng Chưa Đóng Cửa</a>
        <div class="mb-1 small text-muted text-truncate"><a href="/truyen-tac-gia/am-ma-su-24" class="text-info text-decoration-none">Ám Ma Sư</a></div>
        <div class="d-flex gap-2 flex-wrap small mt-1">
          <span class="badge bg-info text-dark">112 chương</span>
          <span class="badge bg-success">Full</span>
          <span class="badge bg-light text-dark">Huyền Huyễn</span>
        </div>
      </div>
    </div>
  </div>
</div>
</body></html>
''';

  // `/the-loai`: danh mục là `a.dropdown-item` + `<i>`.
  const catsPage = '''
<html><body>
<div class="mega-col">
  <div class="mega-col-title">Thể loại</div>
  <a class="dropdown-item text-nowrap" href="/huyen-huyen"><i class="fa fa-tag genre-icon"></i>Huyền Huyễn</a>
  <a class="dropdown-item text-nowrap" href="/tien-hiep"><i class="fa fa-tag genre-icon"></i>Tiên Hiệp</a>
  <a class="dropdown-item text-nowrap" href="/ngon-tinh"><i class="fa fa-tag genre-icon"></i>Ngôn Tình</a>
</div>
</body></html>
''';

  // Trang chi tiết: bìa `novel-cover-img` (host bất kỳ), `Độ dài` có dấu
  // xuống dòng, `#desc` là bài SEO rồi tới khối giới thiệu thật `bg-light`.
  const detailPage = '''
<html><head><title>Vạn Cổ Chí Tôn - TruyenHub</title></head>
<body>
<h1 class="h4 fw-bold mb-2 text-truncate novel-title" title="Vạn Cổ Chí Tôn">Vạn Cổ Chí Tôn</h1>
<div class="novel-cover-outer d-flex align-items-center justify-content-center p-3">
  <div class="novel-cover-inner">
    <img class="novel-cover-img w-100 object-cover object-center"
         src="https://static.truyenfull.live/cover/o/abc/van-co-chi-ton.jpg" width="150" height="auto"
         alt="Bìa truyện Vạn Cổ Chí Tôn">
  </div>
</div>
<div><b>Tác giả:</b> <a href="/truyen-tac-gia/thai-nhat-sinh-thuy-2" title="Thái Nhất Sinh Thủy">Thái Nhất Sinh Thủy</a></div>
<div><b>Trạng thái:</b> <span class="fw-semibold badge bg-success">Hoàn thành</span></div>
<div class="mb-1"><b>Độ dài:</b> <span class="fw-bold">3764</span> Chương</div>
<div><a href="/huyen-huyen" class="badge genre-link" title="Thể loại: Huyền Huyễn">Huyền Huyễn</a>
<a href="/tien-hiep" class="badge genre-link" title="Thể loại: Tiên Hiệp">Tiên Hiệp</a></div>
<div class="tab-pane fade show active" id="desc">Bài SEO tự động giới thiệu truyện cho bạn đọc.</div>
<div class="bg-light rounded-3 p-3 mb-3">Vạn Cổ Chí Tôn kể về một thiếu niên.<br><br>Hắn quyết chí tu luyện.</div>
<div class="chapter-list">
<a href="https://truyenhub.net/truyen/van-co-chi-ton/chuong-1" class="list-group-item chapter-row" data-title="vạn cổ chí tôn - chương 1: kẻ thù một mất một còn">Chương 1</a>
<a href="https://truyenhub.net/truyen/van-co-chi-ton/chuong-2" class="list-group-item chapter-row" data-title="vạn cổ chí tôn - chương 2: đao cùn">Chương 2</a>
</div>
</body></html>
''';

  // Trang chương: nội dung trong `article.chapter-content`, nút sau là
  // `a.btn-chapter-nav` + `aria-label`.
  const chapterPage1 = '''
<html><head><title>vạn cổ chí tôn - chương 1: kẻ thù - TruyenHub</title></head>
<body>
<div id="chapter-content">
  <article class="chapter-content bg-white rounded-3 shadow-sm p-4 mb-4 mx-auto">
    <div id="ads-chapter-top"></div>"Ngươi mới chính là tân Đế Đại Ân."<br><br>Trời sáng rồi.<br><br>Đất nước sụp đổ.
  </article>
</div>
<a href="https://truyenhub.net/truyen/van-co-chi-ton/chuong-2" class="btn btn-success btn-chapter-nav btn-sm px-3 " aria-label="Chương sau" title="Vạn Cổ Chí Tôn - Chương 2: Đao Cùn">Chương sau</a>
</body></html>
''';

  setUp(() {
    backend = TruyenHubBackend(
      site: kTruyenHubSite,
      client: MockClient((req) async {
        const html = {'content-type': 'text/html; charset=utf-8'};
        final p = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (p == '/danh-sach') {
          return http.Response(listPage, 200, headers: html);
        }
        if (p == '/huyen-huyen') {
          return http.Response(catPage, 200, headers: html);
        }
        if (p == '/the-loai') {
          return http.Response(catsPage, 200, headers: html);
        }
        if (p == '/truyen/van-co-chi-ton') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (p == '/truyen/van-co-chi-ton/chuong-1') {
          return http.Response(chapterPage1, 200, headers: html);
        }
        return http.Response('<html></html>', 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenhub'));
  });

  test('browse & category read story cards', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(2));
    expect(stories.first.id, 'van-co-chi-ton');
    expect(stories.first.name, 'Vạn Cổ Chí Tôn');
    expect(stories.first.poster.url, contains('lh3.googleusercontent.com'));
    expect(stories.first.chapterCount, 3764);
    expect(stories.first.statusName, 'Full');
    expect(stories.first.author, 'Thái Nhất Sinh Thủy');

    // Thẻ 2: badge màu khác nhưng vẫn lấy đúng count (thứ 1) + status (thứ 2).
    expect(stories.last.poster.url, contains('static.truyenfull.live'));
    expect(stories.last.chapterCount, 1380);
    expect(stories.last.statusName, 'Đang ra');

    final cat = await backend.fetchStories(
      filter: StoryFilter(
        category: const Category(
          id: 'huyen-huyen',
          name: 'Huyền Huyễn',
          slug: 'huyen-huyen',
        ),
      ),
    );
    expect(cat, hasLength(1));
    expect(cat.first.name, contains('Đạo Quán'));
    expect(cat.first.chapterCount, 112);
    expect(cat.first.statusName, 'Full');
  });

  test('categories read from /the-loai dropdown', () async {
    final cats = await backend.fetchCategories();
    final ids = cats.map((c) => c.id).toList();
    expect(ids, containsAll(['huyen-huyen', 'tien-hiep', 'ngon-tinh']));
    expect(cats.firstWhere((c) => c.id == 'ngon-tinh').name, 'Ngôn Tình');
  });

  test('detail -> full chapters -> select list -> content', () async {
    final detail = await backend.fetchStoryDetail('van-co-chi-ton');
    expect(detail.name, 'Vạn Cổ Chí Tôn');
    expect(detail.author, 'Thái Nhất Sinh Thủy');
    expect(detail.statusName, contains('Hoàn'));
    expect(detail.genres, containsAll(['Huyền Huyễn', 'Tiên Hiệp']));
    expect(detail.chapterCount, 3764);
    expect(detail.poster.url, contains('static.truyenfull.live'));
    // Synopsis = khối giới thiệu thật, KHÔNG phải bài SEO `#desc`.
    expect(detail.synopsis, contains('quyết chí tu luyện'));
    expect(detail.synopsis, isNot(contains('SEO')));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, hasLength(2));
    expect(chapters.first.index, 1);
    expect(chapters.first.id, 'van-co-chi-ton/chuong-1');
    // Tên chương lấy từ `data-title` (đã viết hoa chữ đầu).
    expect(chapters.first.name, 'Chương 1: kẻ thù một mất một còn');

    final select = await backend.fetchChapterSelectList(detail.id);
    expect(select.first.number, 1);
    expect(select.last.number, 2);

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.bookId, detail.id);
    expect(content.paragraphs, hasLength(3));
    expect(content.paragraphs.first, contains('tân Đế'));
    expect(content.nextId, 'van-co-chi-ton/chuong-2');
    expect(content.prevId, isNull);
  });
}
