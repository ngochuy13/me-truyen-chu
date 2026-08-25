import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/yeutruyen/yeutruyen_backend.dart';
import 'package:metruyen_moi/services/sources/yeutruyen/yeutruyen_site.dart';

/// Endpoint test cho nguồn **yeutruyen.me** — MockClient với HTML mô phỏng theme
/// UIkit tự chế (không phải Madara). Mọi path dựng theo `YeuTruyenSite`.
void main() {
  late YeuTruyenBackend backend;
  final calls = <http.Request>[];

  // Một thẻ truyện trên trang danh sách (home / thể loại / sắp xếp / tìm kiếm).
  const listCard = '''
<div id="page-moi" class="uk-cover-container uk-inline uk-inline-clip uk-transition-toggle">
  <img data-src="https://yeutruyen.me/wp-content/uploads/2026/08/yeu-phi.jpg" class="slider-image wptangtoc-lazy">
  <span class="tien-to"><span class="tien_to trang_thai_full">Full</span></span>
  <div class="uk-position-bottom uk-overlay uk-overlay-primary uk-text-center">
    <h3 class="de-cu-title">YÊU PHI CỐ NHỊ<div class="chap-title"><a href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-10"><span class="chap-text"><span>Chương 10</span></span></a></div></h3>
  </div>
  <a class="uk-position-cover" href="https://yeutruyen.me/yeu-phi-co-nhi/"></a>
</div>
''';

  // Trang danh sách: một thẻ truyện (footer lồng thêm một khối ảnh + overlay
  // là "nhiễu" — chiếm luôn cả class uk-cover-container nhưng không có de-cu-title).
  const listPage =
      '''
<h2><a href="https://yeutruyen.me/co-dai/">Cổ Đại</a></h2>
$listCard
<!-- nhiễu: khối dropdown/footer cũng mang class uk-cover-container -->
<div class="uk-cover-container"><img data-src="https://yeutruyen.me/wp-content/x.jpg"></div>
''';

  // Trang chi tiết — tên, bìa, thể loại, trạng thái, tóm tắt + 22 chương.
  const detailPage = '''
<div class="uk-section">
<h1><a class="title-truyen" href="">YÊU PHI CỐ NHỊ</a></h1>
<div class="image-truyen uk-card"><img data-src="https://yeutruyen.me/wp-content/uploads/2026/08/yeu-phi.jpg"></div>
<ul class="info-truyen uk-list uk-list-divider">
  <li><b>Tác giả:</b></li>
  <li><b>Thể Loại:</b>  <a href="https://yeutruyen.me/co-dai/" rel="category tag">Cổ Đại</a></li>
  <li><b>Trạng Thái:</b> Hoàn thành</li>
</ul>
<div class="noi-dung">
  <p>VĂN ÁN: Kiếp trước, ta là yêu phi nổi danh.</p>
</div>
</div>
<ul class="uk-subnav uk-margin-top list-chap" uk-switcher>
  <li><a href="#">Danh Sách Chương</a></li>
</ul>
<ul class="uk-switcher"><li><div class="list">
  <div class=""><a class="chap-title" href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-2" title="Chương 2">Chương 2</a></div>
  <div class=""><a class="chap-title" href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-1" title="Chương 1">Chương 1</a></div>
</div></li></ul>
''';

  // Trang nội dung chương — khối `reading` chỉ chứa `<p>` phẳng, đóng bằng
  // `</div>` rồi tới khối điều hướng `chap-nav` (y hệt trang thật).
  const chapterPage = '''
<title>Chương 1 - yeutruyen.net</title>
<div class="uk-article">
<h2><a class="chapter-title" href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-1" title="YÊU PHI CỐ NHỊ - Chương 1">Chương 1</a></h2>
<div class="chap-nav uk-text-center">
  <a class="uk-button uk-button-primary disabled" href="#" id="prev_chap">Prev</a>
  <a class="uk-button uk-button-primary" id="next_chap" href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-2">Next</a>
</div>
</div>

<div class="uk-width-1-1 reading">
  <p>Kiếp trước, ta là yêu phi nổi danh cả trong chính sử lẫn dã sử.</p>
  <p>Ta cậy sắc làm càn, ép vị hoàng đế vì ta mà ba lần muốn phế hậu.</p>
</div>
<div class="chap-nav uk-text-center">
  <a class="uk-button uk-button-primary" id="next_chap" href="https://yeutruyen.me/yeu-phi-co-nhi/chuong-2">Next</a>
</div>
''';

  // Trang chủ — có thanh sidebar "danh mục" thể loại.
  const homePage =
      '''
<div class="uk-accordion-content"><ul class="uk-nav danh-muc">
  <li class="cat-item"><a class="menu-item" href="/ngoc"><span uk-icon></span> Ngọc</a></li>
  <li class="cat-item"><a class="menu-item" href="/ngon-tinh"><span uk-icon></span> Ngôn Tình</a></li>
  <li class="cat-item"><a class="menu-item" href="/trong-sinh"><span uk-icon></span> Trọng Sinh</a></li>
</ul></div>
$listCard
''';

  setUp(() {
    calls.clear();
    backend = YeuTruyenBackend(
      site: kYeuTruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path == '/yeu-phi-co-nhi/chuong-1') return html(chapterPage);
        if (path == '/yeu-phi-co-nhi/') return html(detailPage);
        if (path.startsWith('/the-loai/')) return html(listPage);
        if (path.startsWith('/moi-')) return html(listPage);
        if (path.startsWith('/page/')) return html(listPage);
        if (path == '/') return html(homePage);
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test(
    'fetchStories: sort path theo kiểu sắp xếp, bóc thẻ danh sách',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      expect(stories, hasLength(1));
      expect(stories.first.id, 'yeu-phi-co-nhi');
      expect(stories.first.name, 'YÊU PHI CỐ NHỊ');
      expect(stories.first.latestIndex, 10);
      expect(stories.first.statusName, 'Hoàn thành');
      expect(
        stories.first.poster.url,
        'https://yeutruyen.me/wp-content/uploads/2026/08/yeu-phi.jpg',
      );
      // Mặc định sort = latest -> /moi-cap-nhat/.
      expect(calls.last.url.path, '/moi-cap-nhat/');
    },
  );

  test('fetchStories: chọn category -> /the-loai/{slug}/', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'co-dai', name: 'Cổ Đại', slug: 'co-dai'),
      ),
    );
    expect(stories, hasLength(1));
    expect(calls.last.url.path, '/the-loai/co-dai/');
  });

  test(
    'searchStories: /?s=...&post_type=post, từ khoá rỗng không gọi mạng',
    () async {
      final empty = await backend.searchStories('   ');
      expect(empty, isEmpty);
      expect(calls, isEmpty);

      final results = await backend.searchStories('yeu phi');
      expect(results, hasLength(1));
      expect(calls.last.url.path, '/');
      expect(calls.last.url.queryParameters['s'], 'yeu phi');
      expect(calls.last.url.queryParameters['post_type'], 'post');
    },
  );

  test('fetchStoryDetail: bóc tên/bìa/thể loại/trạng thái/tóm tắt', () async {
    final story = await backend.fetchStoryDetail('yeu-phi-co-nhi');
    expect(story.name, 'YÊU PHI CỐ NHỊ');
    expect(story.genres, ['Cổ Đại']);
    expect(story.statusName, 'Hoàn thành');
    expect(story.synopsis, contains('yêu phi nổi danh'));
    expect(calls.last.url.path, '/yeu-phi-co-nhi/');
  });

  test('fetchStoriesByAuthor: nguồn không có tác giả -> trả rỗng', () async {
    final stories = await backend.fetchStoriesByAuthor('bo-qua-xau');
    expect(stories, isEmpty);
  });

  test(
    'fetchChapters: GET chi tiết, bóc toàn bộ chương, sắp tăng dần',
    () async {
      final chapters = await backend.fetchChapters('yeu-phi-co-nhi');
      expect(chapters, hasLength(2));
      expect(chapters.first.id, 'yeu-phi-co-nhi/chuong-1');
      expect(chapters.first.index, 1);
      expect(chapters.last.id, 'yeu-phi-co-nhi/chuong-2');
      expect(calls.last.url.path, '/yeu-phi-co-nhi/');
    },
  );

  test('fetchChapterSelectList: cùng danh sách, sắp theo số chương', () async {
    final navs = await backend.fetchChapterSelectList('yeu-phi-co-nhi');
    expect(navs.map((e) => e.number), [1, 2]);
  });

  test(
    'fetchChapterContent: GET theo path chương, bóc nội dung + next',
    () async {
      final cc = await backend.fetchChapterContent('yeu-phi-co-nhi/chuong-1');
      expect(cc.bookId, 'yeu-phi-co-nhi');
      expect(cc.name, 'Chương 1');
      expect(cc.paragraphs, [
        'Kiếp trước, ta là yêu phi nổi danh cả trong chính sử lẫn dã sử.',
        'Ta cậy sắc làm càn, ép vị hoàng đế vì ta mà ba lần muốn phế hậu.',
      ]);
      expect(cc.nextId, 'yeu-phi-co-nhi/chuong-2');
      expect(cc.prevId, isNull);
      expect(calls.last.url.path, '/yeu-phi-co-nhi/chuong-1');
    },
  );

  test('fetchCategories: bóc sidebar danh mục trang chủ', () async {
    final cats = await backend.fetchCategories();
    expect(cats, hasLength(3));
    expect(cats.first.name, 'Ngọc');
    expect(cats.first.id, 'ngoc');
  });

  test('nguồn đọc chay: không tài khoản, không BXH, không đồng bộ', () async {
    expect(() => backend.login('a', 'b'), throwsA(isA<ApiException>()));
    final rank = await backend.fetchRanking(type: LeaderboardType.overall);
    expect(rank, isEmpty);
    final readings = await backend.fetchReadings();
    expect(readings, isEmpty);
    expect(await backend.fetchBookProgress('yeu-phi-co-nhi'), isNull);
  });
}
