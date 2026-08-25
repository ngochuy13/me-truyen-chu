import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/madara/madara_backend.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Endpoint test dùng chung cho engine **Madara** — MockClient với HTML mô phỏng
/// theme wp-manga. Nguồn thật triển khai `MadaraBackend` (truyendichfree,
/// truyenchu.net, truyenngontinhhay) đều đi qua engine này.
void main() {
  late MadaraBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="c-tabs-item__content">
<div class="tab-thumb c-image-hover"><a href="https://truyendichfree.com/manga/lam-vu-than/" title="Làm Vũ Thần"><img src="https://truyendichfree.com/wp-content/uploads/2024/01/lam-vu-than.jpg" class="img-responsive"></a></div>
<div class="tab-item">
<div class="post-title"><h3><a href="https://truyendichfree.com/manga/lam-vu-than/">Làm Vũ Thần</a></h3></div>
<div class="post-content_item"><div class="summary-content">OnGoing</div></div>
</div>
</div>
<div class="c-genres"><ul>
<li><a href="https://truyendichfree.com/manga-genre/huyen-huyen/">Huyền Huyễn</a></li>
<li><a href="https://truyendichfree.com/manga-genre/tien-hiep/">Tiên Hiệp</a></li>
</ul></div>
''';

  const detailPage = '''
<div class="profile-manga">
<div class="summary_image"><a><img src="https://truyendichfree.com/wp-content/uploads/2024/01/lam-vu-than.jpg"></a></div>
<div class="post-title"><h1>Làm Vũ Thần</h1></div>
<div class="author-content"><a href="https://truyendichfree.com/manga-author/ngo-hieu/">Ngô Hiếu</a></div>
<div class="genres-content"><a href="https://truyendichfree.com/manga-genre/huyen-huyen/">Huyền Huyễn</a> <a href="https://truyendichfree.com/manga-genre/tien-hiep/">Tiên Hiệp</a></div>
<div class="post-content_item"><div class="summary-heading"><h5>Status</h5></div><div class="summary-content">OnGoing</div></div>
<div class="manga-excerpt">[Cổ điển] Tóm tắt về bộ truyện này.</div>
</div>
''';

  const ajaxChapters = '''
<li class="wp-manga-chapter"><a href="https://truyendichfree.com/manga/lam-vu-than/chuong-2-pha-gioi/">Chương 2</a></li>
<li class="wp-manga-chapter"><a href="https://truyendichfree.com/manga/lam-vu-than/chuong-1-su-khoi-dau/">Chương 1</a></li>
''';

  const chapterPage = '''
<title>Chương 3 - Làm Vũ Thần | Truyện Dịch Free</title>
<div class="reading-content">
<div class="text-left">
<p>Đoạn một của chương.</p>
<p>Đoạn hai của chương.</p>
</div>
</div>
<div class="reading-content">
<h5 class="widget-title">Có thể bạn quan tâm</h5>
</div>
<div class="nav-links">
<a class="prev_page" href="https://truyendichfree.com/manga/lam-vu-than/chuong-2-pha-gioi/">Chương 2</a>
<a class="next_page" href="https://truyendichfree.com/manga/lam-vu-than/chuong-4-thuc-tinh/">Chương 4</a>
</div>
''';

  const genrePage = '''
<div class="c-blog__item"><div class="post-title"><h3><a href="https://truyendichfree.com/manga/lam-vu-than/">Làm Vũ Thần</a></h3></div></div>
''';

  setUp(() {
    calls.clear();
    backend = MadaraBackend(
      site: kTruyenDichFreeSite,
      client: MockClient((req) async {
        calls.add(req);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path == '/manga/lam-vu-than/chuong-3-thuc-tinh/') {
          return html(chapterPage);
        }
        if (path.endsWith('/ajax/chapters/')) return html(ajaxChapters);
        if (path == '/manga/lam-vu-than/') return html(detailPage);
        if (path.startsWith('/manga-genre/')) return html(genrePage);
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET trang chủ, bóc item danh sách', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(1));
    expect(stories.first.id, 'lam-vu-than');
    expect(stories.first.name, 'Làm Vũ Thần');
    expect(
      stories.first.poster.url,
      'https://truyendichfree.com/wp-content/uploads/2024/01/lam-vu-than.jpg',
    );
  });

  test('fetchStories: có category -> GET /manga-genre/{slug}', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'huyen-huyen',
          name: 'Huyền Huyễn',
          slug: 'huyen-huyen',
        ),
      ),
    );
    expect(stories, hasLength(1));
    expect(calls.last.url.path, '/manga-genre/huyen-huyen/');
  });

  test(
    'fetchStoryDetail: GET /manga/{slug}, bóc chi tiết + trạng thái',
    () async {
      final story = await backend.fetchStoryDetail('lam-vu-than');
      expect(story.name, 'Làm Vũ Thần');
      expect(story.author, 'Ngô Hiếu');
      expect(story.authorId, 'ngo-hieu');
      expect(story.genres, ['Huyền Huyễn', 'Tiên Hiệp']);
      expect(story.statusName, 'Đang ra');
      expect(story.synopsis, contains('Tóm tắt về bộ truyện này.'));
      expect(calls.last.url.path, '/manga/lam-vu-than/');
    },
  );

  test('fetchChapters: POST AJAX, sắp tăng dần theo số chương', () async {
    final chapters = await backend.fetchChapters('lam-vu-than');
    expect(chapters, hasLength(2));
    expect(chapters.first.id, 'lam-vu-than/chuong-1-su-khoi-dau');
    expect(chapters.first.index, 1);
    expect(chapters.last.id, 'lam-vu-than/chuong-2-pha-gioi');
    expect(calls.last.method, 'POST');
    expect(calls.last.url.path, '/manga/lam-vu-than/ajax/chapters/');
  });

  test('fetchChapterContent: GET theo đúng đường dẫn chương', () async {
    final cc = await backend.fetchChapterContent(
      'lam-vu-than/chuong-3-thuc-tinh',
    );
    expect(cc.bookId, 'lam-vu-than');
    expect(cc.paragraphs, ['Đoạn một của chương.', 'Đoạn hai của chương.']);
    expect(cc.nextId, 'lam-vu-than/chuong-4-thuc-tinh');
    expect(cc.prevId, 'lam-vu-than/chuong-2-pha-gioi');
    expect(calls.last.url.path, '/manga/lam-vu-than/chuong-3-thuc-tinh/');
  });

  test('fetchCategories: GET trang chủ, bóc thể loại sidebar', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
  });
}
