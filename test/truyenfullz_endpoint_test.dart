import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenfullz/truyenfullz_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfullz/truyenfullz_site.dart';

/// Endpoint test cho nguồn **TruyenFullz** (`truyenfullz.com`) — MockClient.
void main() {
  late TruyenFullzBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="story-item">
  <a href="https://truyenfullz.com/truyen/gui-anh-lich-bay" class="d-block text-decoration-none">
    <div class="story-item__image"><img src="https://trfullz.8cache.com/i.jpg" class="img-fluid"></div>
    <h3 class="story-item__name story-name ">Gửi Anh Lịch Bay</h3>
    <div class="list-badge"><span class="story-item__badge badge text-bg-secondary">10</span><span class="story-item__badge badge text-bg-primary">Hoàn</span></div>
  </a>
</div>
''';

  const searchPage = '''
<div class="story-item-list d-flex align-items-center position-relative mb-2">
  <a href="https://truyenfullz.com/truyen/yeu-em-thien-truong" class="d-block story-item-list__image"><img src="https://trfullz.8cache.com/s.jpg" class="img-fluid"></a>
  <div class="story-info"><div class="d-flex flex-column">
    <a href="https://truyenfullz.com/truyen/yeu-em-thien-truong" class="story-name ">Yêu Em Thiên Trường</a>
    <a href="https://truyenfullz.com/tac-gia/cu-tieu-diec" class="author-name">Cư Tiểu Diệc</a>
  </div></div>
</div>
''';

  const detailPage = '''
<meta property="og:title" content="Gửi Anh Lịch Bay - Truyenfullz.com">
<meta property="og:image" content="https://trfullz.8cache.com/i.jpg">
<div class="story-detail__top--desc"><p>Một synopsis.</p></div>
<p class="mb-1"><strong>Tác giả:</strong><a href="https://truyenfullz.com/tac-gia/khuyet-danh">Khuyết Danh</a></p>
<div class="d-flex align-items-center flex-wrap"><a href="https://truyenfullz.com/the-loai/do-thi">Đô Thị</a></div>
<p class="mb-1"><strong>Số chương đã ra:</strong><span>19</span></p>
<p class="mb-1"><strong>Trạng thái:</strong><span>Hoàn thành</span></p>
<div class="rate-story__value"><span class="ratingValue">8</span></div>
<div class="story-detail__list-chapter--list"><ul>
  <li data-chuong="1: "><a href="https://truyenfullz.com/truyen/gui-anh-lich-bay/chuong-1">Chương 1</a></li>
  <li data-chuong="2: "><a href="https://truyenfullz.com/truyen/gui-anh-lich-bay/chuong-2">Chương 2</a></li>
</ul></div>
''';

  const chapterPage = '''
<title>Gửi Anh Lịch Bay Chương 1 - Truyenfullz.com</title>
<div class="chapter-content"><article><p>Đoạn một.</p><p>Đoạn hai.</p></article></div>
<a href="https://truyenfullz.com/truyen/gui-anh-lich-bay/chuong-2" title="Chương tiếp">Chương tiếp</a>
''';

  const categoriesPage = '''
<a href="https://truyenfullz.com/the-loai/do-thi">Đô Thị</a>
''';

  setUp(() {
    calls.clear();
    backend = TruyenFullzBackend(
      site: kTruyenFullzSite,
      client: MockClient((req) async {
        calls.add(req);
        final path = req.url.path;
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        if (path.startsWith('/truyen/') && path.contains('/chuong-')) {
          return html(chapterPage);
        }
        if (path.startsWith('/truyen/')) return html(detailPage);
        if (path == '/tim-kiem') return html(searchPage);
        if (path == '/') return html(categoriesPage);
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test(
    'fetchStories: GET /tat-ca; chọn thể loại thì /the-loai/{slug}',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      expect(stories, hasLength(1));
      expect(stories.first.id, 'gui-anh-lich-bay');
      expect(calls.last.url.path, '/tat-ca');

      calls.clear();
      await backend.fetchStories(
        filter: const StoryFilter(
          category: Category(id: 'do-thi', name: 'Đô Thị', slug: 'do-thi'),
        ),
      );
      expect(calls.last.url.path, '/the-loai/do-thi');
    },
  );

  test('searchStories: GET /tim-kiem?key_word=', () async {
    final found = await backend.searchStories('thien');
    expect(found, isNotEmpty);
    expect(calls.last.url.path, '/tim-kiem');
    expect(calls.last.url.queryParameters['key_word'], 'thien');
  });

  test('fetchStoryDetail: GET /truyen/{slug}', () async {
    final story = await backend.fetchStoryDetail('gui-anh-lich-bay');
    expect(story.name, 'Gửi Anh Lịch Bay');
    expect(story.author, 'Khuyết Danh');
    expect(calls.last.url.path, '/truyen/gui-anh-lich-bay');
  });

  test('fetchCategories: GET / (home)', () async {
    final cats = await backend.fetchCategories();
    expect(cats, hasLength(1));
    expect(cats.first.id, 'do-thi');
  });

  test('fetchChapters: GET /truyen/{slug}, bóc list nhúng', () async {
    final chapters = await backend.fetchChapters('gui-anh-lich-bay');
    expect(chapters, hasLength(2));
    expect(chapters.first.id, 'gui-anh-lich-bay/1');
    expect(calls.last.url.path, '/truyen/gui-anh-lich-bay');
  });

  test('fetchChapterContent: GET /truyen/{slug}/chuong-{n}', () async {
    final cc = await backend.fetchChapterContent('gui-anh-lich-bay/1');
    expect(cc.bookId, 'gui-anh-lich-bay');
    expect(cc.paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    expect(cc.nextId, 'gui-anh-lich-bay/2');
    expect(calls.last.url.path, '/truyen/gui-anh-lich-bay/chuong-1');
  });
}
