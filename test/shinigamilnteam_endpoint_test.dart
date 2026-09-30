import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/shinigamilnteam/shinigamilnteam_backend.dart';
import 'package:metruyen_moi/services/sources/shinigamilnteam/shinigamilnteam_parser.dart';
import 'package:metruyen_moi/services/sources/shinigamilnteam/shinigamilnteam_site.dart';

/// Endpoint test cho nguồn **Shinigami LN** (`shinigamilnteam.com`) — site tự
/// dựng, render server. Fixture cắt từ markup thật (đã cào 2026-09): thẻ
/// `div.glitem`, phân trang `/trang/{n}`, chương chia tập trong `#svol`.
void main() {
  late ShinigamiLnBackend backend;
  late List<String> requested;

  const empty =
      '<html><body><main id="main"><div class="box"><div class="bcontent">'
      '<div class="gridlist"></div></div></div></main></body></html>';

  String card(String id, String name, String cover) =>
      '<div class="glitem"><a class="image" href="/truyen/$id" '
      'style="background-image: url(&quot;$cover&quot;), '
      'url(/asset/img/default-story.jpg);"></a><div class="info">'
      '<a class="story" href="/truyen/$id">$name</a></div></div>';

  // Trang danh sách: thẻ trong `<main>`, bảng xếp hạng cột phải (ngoài
  // `<main>`) cũng trỏ `/truyen/...` nhưng không phải thẻ truyện.
  String listPage(List<String> cards) =>
      '<html><body><div class="menu"><a class="item" href="/">TRANG CHỦ</a>'
      '</div><main id="main"><div class="box"><div class="btitle">TIỂU THUYẾT'
      '</div><div class="bcontent"><div class="gridlist">${cards.join()}</div>'
      '<div class="glmore"><a class="page button current" href="/tieu-thuyet">'
      '1</a></div></div></div></main><div id="rpanel"><div class="tab '
      'ranklist"><a class="item" href="/truyen/5-boushoku"><div class="index">'
      '1</div><div class="rtitle">Boushoku</div></a></div></div></body></html>';

  final breakersCard = card(
    '17-breakers',
    '브레이커즈 - Breakers',
    '/anh/e42fea0af3546a537d6a:c1c597222fc6b602f3/19.jpg',
  );
  final moonlightCard = card(
    '110-legendary-moonlight-sculptor',
    '달빛 조각사 - Nhà Điêu Khắc Ánh Trăng Huyền Thoại.',
    '/anh/f40ae72462a9473b:6d9f954a3eb6bb5c/Legendary Moonlight.jpg ',
  );
  final xamNhanCard = card(
    '132-xam-nhan',
    'Xàm Nhân',
    '/anh/14ba5534ad92d5f7:817418dacb82dc29/Ảnh bìa.jpg',
  );
  final mariaCard = card(
    '133-akugyaku-no-black-maria',
    'Akugyaku no Black Maria',
    'https://dictionary.cambridge.org/vi/images/thumb/black.jpg',
  );
  final luciaMangaCard = card(
    '147--lucia-manhwa-',
    '루시아 - Lucia (Manhwa)',
    '/anh/aa:bb/lucia.jpg',
  );

  const genresPage = '''
<html><body><div class="menu"><a class="item" href="/the-loai">THỂ LOẠI</a></div>
<main id="main"><div class="box" id="genre"><h1 class="btitle">THỂ LOẠI</h1><div class="bcontent"><a href="/the-loai/Action">Action</a><a href="/the-loai/Slice of Life">Slice of Life</a><a href="/the-loai/Web Novel">Web Novel</a></div></div></main>
</body></html>
''';

  // Chi tiết: mô tả dùng thực thể có tên, ghi chú nhóm dịch sau `<hr>`; tập 2
  // có id chương NHỎ hơn tập 1 (thứ tự đọc != thứ tự id); tập cuối rỗng.
  const detailPage = '''
<html><head><title>Đọc truyện 브레이커즈 - Breakers - Shinigami Light Novel Team</title><meta property="og:title" content="Đọc truyện 브레이커즈 - Breakers"></head><body>
<main id="main"><h1 id="storytitle">브레이커즈 - BREAKERS</h1><div id="sinfo"><div class="box"><div class="btitle">THÔNG TIN</div><div class="bcontent"><div class="image" style="background-image: url(&quot;/anh/a53df751372e2359ebb884833b88d0ace86e3b042d44/Breakers.jpg&quot;), url(/asset/img/default-story.jpg);"></div><div class="field"><div class="key">THAM GIA</div><div class="value"><a href="/thanh-vien/remy.html">Zolnes</a><a href="/thanh-vien/rin.html">, Rin</a></div></div><div class="field"><div class="key">TÁC GIẢ</div><div class="value">Chwiryong</div></div><div class="field"><div class="key">THỂ LOẠI</div><div class="value"><a href="/the-loai/Action">Action</a><a href="/the-loai/Adventure">, Adventure</a><a href="/the-loai/Super Natural">, Super Natural</a></div></div><div class="field"><div class="key">LOẠI TRUYỆN</div><div class="value">Web Novel</div></div><div class="field"><div class="key">TÌNH TRẠNG</div><div class="value"><a href="/tinh-trang/Đang tiến hành">Đang tiến hành</a></div></div><div class="field"><div class="key">LƯỢT XEM</div><div class="value">560445</div></div></div></div></div>
<div id="sright"><div class="box" id="sdetail"><div class="btitle">MÔ TẢ</div><input id="opdetail" type="checkbox"><div class="bcontent"><p><span>Một ch&agrave;ng trai đ&atilde; bị mắc kẹt v&agrave;o thế giới Knight Saga.&nbsp;</span></p><p>&ldquo;Để tồn tại cậu phải thay đổi số mệnh.&rdquo;</p><hr><ul><li>Bản dịch thuộc bởi Shinigami-Team</li><li>Nghi&ecirc;m cấm sao ch&eacute;p</li></ul></div><div class="bmore"><label for="opdetail">XEM THÊM</label></div></div>
<div class="box" id="svol"><div class="btitle">DANH SÁCH TẬP</div><div class="bcontent"><input id="vol-0" type="radio" name="vol" checked="false"><div class="vol"><label class="vtitle" for="vol-0">Vol 1</label><div class="vinfo"><div class="image" style="background-image: url(&quot;/anh/x/Breakers.jpg&quot;), url(/asset/img/default-story.jpg);"></div></div><div class="clist"><a class="chapter" href="/doc-truyen/201-mo-dau.html"><div class="ctitle">Mở Đầu</div><div class="cdate">18:39 24/04/2018</div></a><a class="chapter" href="/doc-truyen/202-chuong-1-khoi-dau.html"><div class="ctitle">Chương 1: Khởi Đầu</div><div class="cdate">18:39 24/04/2018</div></a></div></div><input id="vol-1" type="radio" name="vol" checked="false"><div class="vol"><label class="vtitle" for="vol-1">Vol 2</label><div class="vinfo"></div><div class="clist"><a class="chapter" href="/doc-truyen/286-chuong-9-dong-minh.html"><div class="ctitle">Chương 9: Đồng Minh</div><div class="cdate">19:02 24/04/2018</div></a><a class="chapter" href="/doc-truyen/66-chuong-10-dong-minh-p-2-.html"><div class="ctitle">Chương 10: Đồng Minh (P.2)</div><div class="cdate">19:02 24/04/2018</div></a></div></div><input id="vol-2" type="radio" name="vol" checked="checked"><div class="vol"><label class="vtitle" for="vol-2"></label><div class="vinfo"></div><div class="clist"></div></div></div></div>
<div class="box"><div class="btitle">BÌNH LUẬN</div></div></div></main>
</body></html>
''';

  // Trang đọc: `div.content.noselect` rồi `div.direct` (a.prev / a.cur / a.next).
  const chapterPage = '''
<html><head><title>Chương 1: Khởi Đầu - Shinigami Light Novel Team</title></head>
<body oncopy="return false"><div id="read"><div class="info"><div class="ttitle">브레이커즈 - Breakers</div><h1 class="title">Chương 1: Khởi Đầu</h1><div class="stitle">Vol 1</div></div><div class="content noselect"><p><span style="font-weight:400;">Tái bản.</span></p><p><span style="font-weight:400;">&quot;Wahhhh, không phải đồ họa quá hoàn hảo sao?&quot;</span></p><hr /><p><span>Chân thành cảm ơn!</span></p></div><div class="direct"><a class="prev" href="/doc-truyen/201-mo-dau.html">CHƯƠNG TRƯỚC</a><a class="cur" href="/truyen/17-breakers">MỤC LỤC</a><a class="next" href="/doc-truyen/286-chuong-9-dong-minh.html">CHƯƠNG SAU</a></div></div>
<div class="hidden" id="qdirect"><div class="direct"><a class="prev" href="/doc-truyen/999-khac.html"></a></div></div></body></html>
''';

  // Chương "Ảnh minh hoạ" (kiểu chương đầu tập 1 của Boushoku): chỉ có
  // `<img>`, không có chương trước, chương sau là `201-mo-dau`.
  const illustrationPage = '''
<html><body><div id="read"><div class="info"><h1 class="title">Ảnh minh hoạ</h1><div class="stitle">Vol 1</div></div><div class="content noselect"><p><img src="/anh/aa/1.png" /><img src="/anh/bb/2.png" /></p></div><div class="direct"><a class="cur" href="/truyen/17-breakers">MỤC LỤC</a><a class="next" href="/doc-truyen/201-mo-dau.html">CHƯƠNG SAU</a></div></div></body></html>
''';

  setUp(() {
    requested = [];
    final routes = <String, String>{
      '/tieu-thuyet': listPage([breakersCard, moonlightCard]),
      '/tu-sang-tac': listPage([xamNhanCard]),
      '/truyen-tranh': listPage([luciaMangaCard]),
      '/the-loai': genresPage,
      '/the-loai/Slice of Life': listPage([mariaCard, luciaMangaCard]),
      '/tinh-trang/Đã hoàn thành': listPage([luciaMangaCard, xamNhanCard]),
      '/truyen/17-breakers': detailPage,
      '/doc-truyen/202-chuong-1-khoi-dau.html': chapterPage,
      '/doc-truyen/67-anh-minh-hoa.html': illustrationPage,
    };
    backend = ShinigamiLnBackend(
      site: kShinigamiLnSite,
      client: MockClient((req) async {
        const html = {'content-type': 'text/html; charset=utf-8'};
        final p = Uri.decodeComponent(req.url.path);
        requested.add(p);
        return http.Response(routes[p] ?? empty, 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('shinigamilnteam'));
  });

  test('browse reads /tieu-thuyet cards, past last page is empty', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories.map((s) => s.id), [
      '17-breakers',
      '110-legendary-moonlight-sculptor',
    ]);
    expect(stories.first.name, '브레이커즈 - Breakers');
    // Bìa tương đối -> tuyệt đối, dấu cách mã hoá, khoảng trắng thừa bỏ.
    expect(
      stories.last.poster.url,
      'https://www.shinigamilnteam.com/anh/f40ae72462a9473b:6d9f954a3eb6bb5c/'
      'Legendary%20Moonlight.jpg',
    );

    final page2 = await backend.fetchStories(
      filter: const StoryFilter(),
      page: 2,
    );
    expect(page2, isEmpty);
    expect(requested.last, '/tieu-thuyet/trang/2');
  });

  test('categories: "Tự sáng tác" first, then /the-loai genres', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), [
      'tu-sang-tac',
      'the-loai/Action',
      'the-loai/Slice of Life',
      'the-loai/Web Novel',
    ]);
    expect(cats.first.name, 'Tự sáng tác');
  });

  test('genre & status pages drop manga, own-works list kept', () async {
    const genre = Category(
      id: 'the-loai/Slice of Life',
      name: 'Slice of Life',
      slug: 'the-loai/Slice of Life',
    );
    final byGenre = await backend.fetchStories(
      filter: const StoryFilter(category: genre),
    );
    expect(byGenre.map((s) => s.id), ['133-akugyaku-no-black-maria']);
    // Bìa ngoài site giữ nguyên.
    expect(byGenre.first.poster.url, contains('dictionary.cambridge.org'));
    expect(requested, contains('/truyen-tranh'));

    final byStatus = await backend.fetchStories(
      filter: const StoryFilter(status: StatusFilter.completed),
    );
    expect(byStatus.map((s) => s.id), ['132-xam-nhan']);
    expect(
      byStatus.first.poster.url,
      'https://www.shinigamilnteam.com/anh/14ba5534ad92d5f7:817418dacb82dc29/'
      '%E1%BA%A2nh%20b%C3%ACa.jpg',
    );

    final own = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'tu-sang-tac',
          name: 'Tự sáng tác',
          slug: 'tu-sang-tac',
        ),
      ),
    );
    expect(own.single.name, 'Xàm Nhân');
    // Tập id truyện tranh chỉ tải một lần cho cả phiên.
    expect(requested.where((p) => p == '/truyen-tranh'), hasLength(1));
  });

  test(
    'search filters the whole catalog locally, accent-insensitive',
    () async {
      final hits = await backend.searchStories('dieu khac anh trang');
      expect(hits.single.id, '110-legendary-moonlight-sculptor');

      final own = await backend.searchStories('XÀM');
      expect(own.single.id, '132-xam-nhan');
      // Danh mục tải một lần rồi nhớ.
      expect(requested.where((p) => p == '/tieu-thuyet'), hasLength(1));

      expect(await backend.searchStories('dieu khac', page: 2), isEmpty);
      expect(await backend.searchStories('   '), isEmpty);
    },
  );

  test('detail -> volume-ordered chapters -> select list -> content', () async {
    final detail = await backend.fetchStoryDetail('17-breakers');
    expect(detail.name, '브레이커즈 - Breakers');
    expect(detail.author, 'Chwiryong');
    expect(detail.statusName, 'Đang tiến hành');
    expect(detail.genres, ['Action', 'Adventure', 'Super Natural']);
    expect(detail.viewCount, 560445);
    expect(detail.chapterCount, 4);
    expect(
      detail.poster.url,
      'https://www.shinigamilnteam.com/anh/'
      'a53df751372e2359ebb884833b88d0ace86e3b042d44/Breakers.jpg',
    );
    // Thực thể có tên đã giải; ghi chú nhóm dịch sau `<hr>` bị bỏ.
    expect(detail.synopsis, startsWith('Một chàng trai đã bị mắc kẹt vào'));
    expect(detail.synopsis, contains('“Để tồn tại'));
    expect(detail.synopsis, isNot(contains('Nghiêm cấm')));

    final chapters = await backend.fetchChapters(detail.id);
    // Thứ tự trang (tập 1 rồi tập 2), KHÔNG theo id; tập rỗng bỏ qua.
    expect(chapters.map((c) => c.id), [
      '201-mo-dau',
      '202-chuong-1-khoi-dau',
      '286-chuong-9-dong-minh',
      '66-chuong-10-dong-minh-p-2-',
    ]);
    expect(chapters.map((c) => c.index), [1, 2, 3, 4]);
    expect(chapters.first.name, 'Vol 1 · Mở Đầu');
    expect(chapters.last.name, 'Vol 2 · Chương 10: Đồng Minh (P.2)');

    final before = requested.length;
    expect(await backend.fetchChapters(detail.id, page: 2), isEmpty);
    expect(requested.length, before, reason: 'page 2 must not hit network');

    final select = await backend.fetchChapterSelectList(detail.id);
    expect(select.map((c) => c.number), [1, 2, 3, 4]);

    final content = await backend.fetchChapterContent(chapters[1].id);
    expect(content.bookId, '17-breakers');
    expect(content.index, 2);
    expect(content.name, 'Vol 1 · Chương 1: Khởi Đầu');
    expect(content.paragraphs.first, 'Tái bản.');
    expect(content.paragraphs[1], startsWith('"Wahhhh'));
    expect(content.paragraphs.last, 'Chân thành cảm ơn!');
    expect(content.prevId, '201-mo-dau');
    expect(content.nextId, '286-chuong-9-dong-minh');
  });

  test('opening a chapter directly looks its index up from detail', () async {
    final content = await backend.fetchChapterContent('202-chuong-1-khoi-dau');
    expect(content.index, 2);
    expect(requested, [
      '/doc-truyen/202-chuong-1-khoi-dau.html',
      '/truyen/17-breakers',
    ]);

    // Lần sau lấy từ bộ nhớ, không tải lại chi tiết.
    await backend.fetchChapterContent('202-chuong-1-khoi-dau');
    expect(requested.where((p) => p == '/truyen/17-breakers'), hasLength(1));
  });

  test('empty chapter page throws ApiException', () async {
    expect(
      backend.fetchChapterContent('404-khong-co'),
      throwsA(isA<ApiException>()),
    );
  });

  test('image-only chapter keeps navigation with a note', () async {
    final content = await backend.fetchChapterContent('67-anh-minh-hoa');
    expect(content.paragraphs, [ShinigamiLnParser.kImageOnlyNote]);
    expect(content.name, 'Vol 1 · Ảnh minh hoạ');
    expect(content.prevId, isNull);
    expect(content.nextId, '201-mo-dau');
  });
}
