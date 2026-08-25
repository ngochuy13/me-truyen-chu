import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenmoiaz/truyenmoiaz_backend.dart';
import 'package:metruyen_moi/services/sources/truyenmoiaz/truyenmoiaz_site.dart';

/// Endpoint test cho nguồn **truyenmoiaz.com** — MockClient với HTML giống đúng
/// markup thật đã probe (WordPress theme tự chế, dòng "mangaaz"). Khuôn:
/// - Danh sách: `<a class="category-grid-card">` + `h3.category-grid-title`.
/// - Tìm kiếm: `/?s={q}` trả về các `category-grid-card`.
/// - Detail `/{slug}/`: `h1.story-detail-title` + thể loại `/the-loai/{slug}`.
/// - Chương `/{slug}/chuong-{n}/`: `div.reader-content#readerContent` +
///   `a.reader-nav-btn` (btnPrevChapter* / btnNextChapter*).
void main() {
  late TruyenMoaZBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="category-grid">
<a href="https://truyenmoiaz.com/truyen/toi-cuu-anh/" class="category-grid-card" title="Tôi Cứu Anh">
<div class="category-grid-cover"><img src="https://truyenmoiaz.com/wp-content/uploads/toi-cuu-anh.jpg" alt="..." loading="lazy"></div>
<h3 class="category-grid-title">Tôi Cứu Anh</h3>
<div class="category-grid-meta"> • 8 chương </div>
</a>
<a href="https://truyenmoiaz.com/truyen/danh-ba/" class="category-grid-card" title="Đánh Bạ">
<div class="category-grid-cover"><img src="https://truyenmoiaz.com/wp-content/uploads/danh-ba.jpg" alt="..." loading="lazy"></div>
<h3 class="category-grid-title">Đánh Bạ</h3>
<div class="category-grid-meta"> • 21 chương </div>
</a>
</div>
<div class="category-list"><a href="https://truyenmoiaz.com/the-loai/huyen-huyen/">Huyền Huyễn</a>
<a href="https://truyenmoiaz.com/the-loai/ngon-tinh/">Ngôn Tình</a></div>
''';

  const detailPage = '''
<div class="story-detail">
<h1 class="story-detail-title">Tôi Cứu Anh</h1>
<div class="story-cover-image"><img src="https://truyenmoiaz.com/wp-content/uploads/toi-cuu-anh.jpg" alt="..."></div>
<div class="story-meta-item"><span class="meta-label">Trạng thái</span><span class="meta-value">Đang cập nhật</span></div>
<div class="story-meta-item"><span class="meta-label">Dịch giả</span><span class="meta-value">Team ABC</span></div>
<div class="story-detail-tags">
<a href="https://truyenmoiaz.com/the-loai/huyen-huyen/">Huyền Huyễn</a>
<a href="https://truyenmoiaz.com/the-loai/ngon-tinh/">Ngôn Tình</a>
</div>
<div class="story-detail-desc"><p>Câu chuyện về việc cứu anh.</p></div>
</div>
<div class="chapter-list">
<a href="https://truyenmoiaz.com/truyen/toi-cuu-anh/chuong-2/">Chương 2: Phần hai</a>
<a href="https://truyenmoiaz.com/truyen/toi-cuu-anh/chuong-1/">Chương 1: Phần một</a>
</div>
''';

  const chapterPage = '''
<title>Tôi Cứu Anh - Chương 1: Phần một | Truyện Moa Z</title>
<div class="reader-content" id="readerContent">
<p>Đoạn một của chương.</p>
<p>Đoạn hai của chương.</p>
</div>
<div class="reader-nav">
<a id="btnPrevChapterTop" href="javascript:void(0)"></a>
<a id="btnNextChapter" href="https://truyenmoiaz.com/truyen/toi-cuu-anh/chuong-2/"></a>
</div>
''';

  setUp(() {
    calls.clear();
    backend = TruyenMoaZBackend(
      site: kTruyenMoaZSite,
      client: MockClient((req) async {
        calls.add(req);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path.endsWith('/chuong-1') || path.endsWith('/chuong-1/')) {
          return html(chapterPage);
        }
        if (path.endsWith('/toi-cuu-anh') || path.endsWith('/toi-cuu-anh/')) {
          return html(detailPage);
        }
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET /moi-cap-nhat, bóc item danh sách', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(2));
    expect(stories.first.id, 'toi-cuu-anh');
    expect(stories.first.name, 'Tôi Cứu Anh');
    expect(stories.first.chapterCount, 8);
    expect(calls.last.url.path, '/moi-cap-nhat');
  });

  test('fetchStories: chọn thể loại -> GET /the-loai/{slug}', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'huyen-huyen',
          name: 'Huyền Huyễn',
          slug: 'huyen-huyen',
        ),
      ),
    );
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/the-loai/huyen-huyen');
  });

  test('searchStories: GET /?s=', () async {
    final stories = await backend.searchStories('toi');
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/');
    expect(calls.last.url.queryParameters['s'], 'toi');
  });

  test('fetchStoryDetail: GET /{slug}, bóc chi tiết', () async {
    final story = await backend.fetchStoryDetail('toi-cuu-anh');
    expect(story.name, 'Tôi Cứu Anh');
    expect(story.statusName, 'Đang cập nhật');
    expect(story.genres, containsAll(['Huyền Huyễn', 'Ngôn Tình']));
    expect(story.synopsis, contains('cứu anh'));
    expect(calls.last.url.path, '/truyen/toi-cuu-anh');
  });

  test('fetchChapters: sắp tăng dần', () async {
    final chapters = await backend.fetchChapters('toi-cuu-anh');
    expect(chapters, hasLength(2));
    expect(chapters.first.id, 'toi-cuu-anh/chuong-1');
    expect(chapters.first.index, 1);
    expect(chapters.first.name, 'Chương 1: Phần một');
  });

  test('fetchChapterContent: GET /{slug}/chuong-{n}', () async {
    final cc = await backend.fetchChapterContent('toi-cuu-anh/chuong-1');
    expect(cc.bookId, 'toi-cuu-anh');
    expect(cc.name, 'Chương 1: Phần một');
    expect(cc.paragraphs, ['Đoạn một của chương.', 'Đoạn hai của chương.']);
    expect(cc.prevId, isNull);
    expect(cc.nextId, 'toi-cuu-anh/chuong-2');
    expect(calls.last.url.path, '/truyen/toi-cuu-anh/chuong-1');
  });

  test('fetchCategories: bóc thể loại từ trang chủ', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), containsAll(['huyen-huyen', 'ngon-tinh']));
  });

  test('nguồn đọc chay: không tài khoản, không BXH', () async {
    await expectLater(
      backend.login('a@b.c', 'x'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(await backend.fetchRanking(type: LeaderboardType.overall), isEmpty);
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('x'), isNull);
    expect(calls, isEmpty);
  });
}
