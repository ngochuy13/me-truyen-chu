import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenchufun/truyenchufun_backend.dart';
import 'package:metruyen_moi/services/sources/truyenchufun/truyenchufun_site.dart';

/// Endpoint test cho nguồn **truyenchu.fun** — MockClient với HTML giống đúng
/// markup thật đã probe. Khuôn:
/// - Danh sách: `<article class="… type-truyen …">` + `h2.entry-title > a`.
/// - Detail `/truyen/{slug}/`: `.story-taxonomies` + `ul.list-chapters`.
/// - Chương `/chapter/{chapterSlug}`: `.entry-content` + `.cnav-btn`.
void main() {
  late TruyenChuFunBackend backend;
  final calls = <Uri>[];

  const homePage = '''
<html><body>
<nav><a href="https://truyenchu.fun/genre/dam-my">Đam mỹ</a>
<a href="https://truyenchu.fun/genre/hai-huoc">Hài hước</a></nav>
<article id="post-880" class="post-880 truyen type-truyen status-publish hentry tac-gia-hoang-sung-nuong tinh-trang-dang-ra genre-dam-my" itemscope>
  <div class="inside-article">
    <header class="entry-header">
      <h2 class="entry-title" itemprop="headline"><a href="https://truyenchu.fun/truyen/long-son" rel="bookmark">Lồng son</a></h2>
      <span class="truyen-views-home">👁 138 lượt xem</span>
      <div class="truyen-cover-acf"><img src="https://truyenchu.fun/wp-content/uploads/2026/06/download.jpeg"></div>
    </header>
    <div class="entry-summary" itemprop="text">
      <p>Motif hợp đồng hôn nhân.</p>
      <p class="read-more-container"><a class="read-more" href="https://truyenchu.fun/truyen/long-son">read more</a></p>
    </div>
  </div>
</article>
<article id="post-737" class="post-737 chapter type-chapter status-publish hentry">
  <h2 class="entry-title" itemprop="headline"><a href="https://truyenchu.fun/chapter/chuong-1-giao-keo" rel="bookmark">Chương 1: Giao kèo</a></h2>
</article>
</body></html>
''';

  const detailPage = '''
<html><body>
<h1 class="entry-title" itemprop="headline">Lồng son</h1>
<div class="story-taxonomies">
  <div class="taxonomy-item"><span class="taxonomy-label">Tác giả :</span> <a href="https://truyenchu.fun/tac-gia/hoang-sung-nuong" rel="tag">Hoàng Sung Nương</a></div>
  <div class="taxonomy-item"><span class="taxonomy-label">Tình trạng :</span> <a href="https://truyenchu.fun/tinh-trang/dang-ra" rel="tag">Đang ra</a></div>
  <div class="taxonomy-item"><span class="taxonomy-label">Genre :</span> <a href="https://truyenchu.fun/genre/dam-my" rel="tag">Đam mỹ</a>, <a href="https://truyenchu.fun/genre/hai-huoc" rel="tag">Hài hước</a></div>
</div>
<div class="entry-content" itemprop="text">
  <div class="truyen-views-box">📊 <span style="color:#d32f2f;">139</span> lượt xem</div>
  <p class="wp-block-paragraph">Motif hợp đồng hôn nhân.</p>
  <p class="wp-block-paragraph">Câu chuyện xoay quanh hôn nhân hợp đồng.</p>
  <h3>Danh sách chương</h3>
  <ul class="list-chapters">
    <li><a href="https://truyenchu.fun/chapter/chuong-1-giao-keo">Chương 1: Giao kèo</a></li>
    <li><a href="https://truyenchu.fun/chapter/chuong-2-nguoi-thua">Chương 2: Người thừa</a></li>
    <li><a href="https://truyenchu.fun/chapter/890">Chương 5: Mặt nạ</a></li>
  </ul>
</div>
</body></html>
''';

  const chapterPage = '''
<html><body>
<h1 class="entry-title" itemprop="headline">Chương 1: Giao kèo</h1>
<div class="entry-content" itemprop="text">
  <div class="chapter-navigation-auto top-nav"><div class="cnav-container">
    <div class="cnav-prev"><span class="cnav-btn cnav-prev disabled">← Đã là chương đầu</span></div>
    <div class="cnav-center"><a href="https://truyenchu.fun/truyen/long-son" class="cnav-btn cnav-back">📖 Về trang truyện</a></div>
    <div class="cnav-next"><a href="https://truyenchu.fun/chapter/chuong-2-nguoi-thua" class="cnav-btn cnav-next">Chương 2: Người thừa →</a></div>
  </div></div>
  <p class="wp-block-paragraph">Mùi thuốc sát trùng lẩn quất trong không khí.</p>
  <p class="wp-block-paragraph">Lâm Tự ngồi lặng lẽ trên chiếc ghế nhựa.</p>
  <hr class="wp-block-separator"/>
  <p class="wp-block-paragraph">Ba ngày sau, cậu có mặt tại văn phòng luật sư.</p>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenChuFunBackend(
      site: kTruyenChuFunSite,
      client: MockClient((req) async {
        calls.add(req.url);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path.startsWith('/chapter/')) return html(chapterPage);
        if (path.startsWith('/truyen/')) return html(detailPage);
        return html(homePage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET / (trang chủ), lọc bỏ article chapter', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(1)); // chỉ giữ article `type-truyen`
    expect(stories.first.id, 'long-son');
    expect(stories.first.name, 'Lồng son');
    expect(stories.first.viewCount, 138);
    expect(calls.last.path, '/');
  });

  test('fetchStories: chọn thể loại -> /genre/{slug}/', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'dam-my', name: 'Đam mỹ', slug: ''),
      ),
    );
    expect(calls.last.path, '/genre/dam-my/');
  });

  test(
    'fetchStories: chọn trạng thái -> /tinh-trang/{slug}/ phân trang',
    () async {
      await backend.fetchStories(
        filter: const StoryFilter(status: StatusFilter.updating),
        page: 2,
      );
      expect(calls.last.path, '/tinh-trang/dang-ra/page/2/');

      calls.clear();
      await backend.fetchStories(
        filter: const StoryFilter(status: StatusFilter.completed),
      );
      expect(calls.last.path, '/tinh-trang/hoan-thanh/');
    },
  );

  test('fetchCategories: bóc menu thể loại từ trang chủ', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), containsAll(['dam-my', 'hai-huoc']));
    expect(cats.firstWhere((c) => c.id == 'dam-my').name, 'Đam mỹ');
  });

  test('searchStories: /page/{n}/?s=, chỉ giữ truyện', () async {
    final stories = await backend.searchStories('long', page: 2);
    expect(stories, hasLength(1));
    expect(stories.first.id, 'long-son');
    expect(calls.last.path, '/page/2/');
    expect(calls.last.queryParameters, {'s': 'long'});

    expect(await backend.searchStories('   '), isEmpty);
  });

  test('fetchStoryDetail: GET /truyen/{slug}/', () async {
    final story = await backend.fetchStoryDetail('long-son');
    expect(story.name, 'Lồng son');
    expect(story.author, 'Hoàng Sung Nương');
    expect(story.authorId, 'hoang-sung-nuong');
    expect(story.statusName, 'Đang ra');
    expect(story.genres, containsAll(['Đam mỹ', 'Hài hước']));
    expect(story.viewCount, 139);
    expect(story.synopsis, contains('Câu chuyện xoay quanh'));
    expect(calls.last.path, '/truyen/long-son');
  });

  test('fetchChapters: GET /truyen/{slug}/, bóc danh sách chương', () async {
    final chapters = await backend.fetchChapters('long-son');
    expect(chapters, hasLength(3));
    expect(chapters.first.id, 'chuong-1-giao-keo');
    expect(chapters.first.index, 1);
    // Chương dùng URL số (không có `chuong-N`) rút index từ tên.
    expect(chapters.last.id, '890');
    expect(chapters.last.index, 5);
    expect(calls.last.path, '/truyen/long-son');
  });

  test('fetchChapterSelectList: tái dùng danh sách chương', () async {
    final nav = await backend.fetchChapterSelectList('long-son');
    expect(nav.map((c) => c.number), [1, 2, 5]);
  });

  test('fetchChapterContent: GET /chapter/{slug} (không / cuối)', () async {
    const id = 'chuong-1-giao-keo';
    final cc = await backend.fetchChapterContent(id);
    expect(cc.bookId, 'long-son');
    expect(cc.name, 'Chương 1: Giao kèo');
    expect(cc.index, 1);
    // Đã bỏ khối điều hướng + separator, chỉ còn 3 đoạn văn.
    expect(cc.paragraphs, [
      'Mùi thuốc sát trùng lẩn quất trong không khí.',
      'Lâm Tự ngồi lặng lẽ trên chiếc ghế nhựa.',
      'Ba ngày sau, cậu có mặt tại văn phòng luật sư.',
    ]);
    expect(cc.prevId, isNull); // chương đầu -> prev disabled
    expect(cc.nextId, 'chuong-2-nguoi-thua');
    expect(calls.last.path, '/chapter/chuong-1-giao-keo'); // không có / cuối
  });

  test('nguồn đọc chay: không tài khoản, không BXH', () async {
    await expectLater(
      backend.login('a@b.c', 'x'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(await backend.fetchRanking(type: LeaderboardType.overall), isEmpty);
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('long-son'), isNull);
    expect(calls, isEmpty); // không cái nào chạm mạng
  });
}
