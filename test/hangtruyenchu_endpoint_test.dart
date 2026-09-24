import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/hangtruyenchu/hangtruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/hangtruyenchu/hangtruyenchu_site.dart';

/// Endpoint test cho nguồn **Tiệm Truyện Chữ** (`hangtruyenchu.com`) — MockClient.
void main() {
  late HangTruyenChuBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div id="story-list-container">
<div class="story-item"><a href="/truyen/2277" class="story-poster-container"><img src="/stories/2277.jpg" class="story-poster" alt="Cửu Tinh Bá Thể Quyết"></a><div class="story-content"><a href="/truyen/2277" class="story-title">Cửu Tinh Bá Thể Quyết</a><div class="story-meta"><span><i class="fa"></i> Author A</span><span><i class="fa"></i> Huyền Huyễn</span><span><i class="fa"></i> 10 chương</span><span>Đang ra</span></div></div></div>
</div>
''';

  const detailPage = '''
<img src="/stories/2277.jpg" class="story-poster">
<h2 class="fw-bold mb-2"><span class="align-middle">Cửu Tinh Bá Thể Quyết</span></h2>
<a href="/tac-gia/Author A" class="tag-pill"><i class="fa-solid fa-user-pen"></i> Author A</a>
<span class="tag-pill text-success">Đang ra</span>
<a href="/danh-sach?cat=huyen-huyen" class="tag-pill">Huyền Huyễn</a>
<div class="stat-val">100</div><div class="stat-label">Lượt xem</div>
<div class="content-text">Tóm tắt truyện.</div>
<span class="text-muted me-3">Người đăng:</span> <a href="/nguoi-dang/updater" class="tag-pill">Updater</a>
<div class="col-md-6"><a href="/doc-truyen/2277/chuong/1" class="chapter-item-link text-truncate">Chương 1</a></div>
''';

  const chapterPage = '''
<title>Chương 1 - Cửu Tinh</title>
<a href="/doc-truyen/2277/chuong/1" class="chapter-nav-btn btn-prev-chap">Trước</a>
<a href="/doc-truyen/2277/chuong/2" class="chapter-nav-btn btn-next-chap">Sau</a>
<div class="chapter-content"><p>Đoạn một.</p><p>Đoạn hai.</p></div>
''';

  setUp(() {
    calls.clear();
    backend = HangTruyenChuBackend(
      site: kHangTruyenChuSite,
      client: MockClient((req) async {
        calls.add(req);
        final path = req.url.path;
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        if (path == '/truyen/2277') return html(detailPage);
        if (path.startsWith('/doc-truyen/')) return html(chapterPage);
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET /danh-sach với sort/status/cat/gender', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(1));
    expect(stories.first.id, '2277');
    expect(calls.last.url.path, '/danh-sach');
    expect(calls.last.url.queryParameters['sort'], 'updated');

    calls.clear();
    await backend.fetchStories(
      filter: const StoryFilter(
        sort: SortOption.newest,
        status: StatusFilter.updating,
        category: Category(
          id: 'tien-hiep',
          name: 'Tiên Hiệp',
          slug: 'tien-hiep',
        ),
        sex: SexFilter.male,
      ),
    );
    final q = calls.last.url.queryParameters;
    expect(q['sort'], 'new');
    expect(q['status'], 'ongoing');
    expect(q['cat'], 'tien-hiep');
    expect(q['gender'], 'nam');
  });

  test('searchStories: GET /danh-sach?keyword=', () async {
    final found = await backend.searchStories('tien');
    expect(found, isNotEmpty);
    expect(calls.last.url.queryParameters['keyword'], 'tien');
  });

  test('fetchStoryDetail: GET /truyen/{id}', () async {
    final story = await backend.fetchStoryDetail('2277');
    expect(story.name, 'Cửu Tinh Bá Thể Quyết');
    expect(story.author, 'Author A');
    expect(calls.last.url.path, '/truyen/2277');
  });

  test('fetchChapters: GET /truyen/{id}, bóc danh sách chương nhúng', () async {
    final chapters = await backend.fetchChapters('2277');
    expect(chapters, hasLength(1));
    expect(chapters.first.id, '2277/1');
    expect(chapters.first.index, 1);
    expect(calls.last.url.path, '/truyen/2277');
  });

  test('fetchChapterContent: GET /doc-truyen/{id}/chuong/{n}', () async {
    final cc = await backend.fetchChapterContent('2277/1');
    expect(cc.bookId, '2277');
    expect(cc.paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    expect(cc.nextId, '2277/2');
    expect(calls.last.url.path, '/doc-truyen/2277/chuong/1');
  });
}
