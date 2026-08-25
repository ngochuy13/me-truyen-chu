import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenfullmoi/truyenfullmoi_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfullmoi/truyenfullmoi_site.dart';

/// Endpoint test cho nguồn **truyenfullmoi.net** — MockClient với HTML giống
/// đúng markup thật đã probe (mã nguồn "truyenfull", nhưng link chương đặt
/// `rel="nofollow"` **trước** `href`, nội dung dùng `<br>` + `div.ads` chèn
/// giữa bài). Khuôn:
/// - Danh sách: `<div class="row" itemtype="Book">` + `h3.truyen-title`.
/// - Detail `/{id}.{số}/`: `h1` + `.info` (`itemprop="author"`, trạng thái).
/// - Chương `/{slug}/chuong-{n}.html`: `#chapter-c` (đã lọc ads + spam).
void main() {
  late TruyenFullMoiBackend backend;
  final calls = <http.Request>[];

  const listPage = '''
<div class="row" itemtype="https://schema.org/Book">
<div class="col-list-image"><div data-image="a.jpg" data-desk-image="https://truyenfullmoi.net/cdn/medias/covers/1/13-enigma_cover_list.jpg" data-classname="cover" class="lazyimg"></div></div>
<div class="col-list-info"><div><span class="glyphicon glyphicon-book"></span><h3 class="truyen-title" itemprop="name"><a href="https://truyenfullmoi.net/enigma.13/" title="Enigma Nhất Quyết" itemprop="url">Enigma Nhất Quyết</a></h3><span class="info">Đô Thị</span></div>
<div class="info"><div><span class="glyphicon glyphicon-user"></span>Vi Nặc Thời Không</div><div>2.043 chương</div></div>
</div></div>
<div class="row" itemtype="https://schema.org/Book">
<div class="col-list-image"><div data-image="b.jpg" data-desk-image="https://truyenfullmoi.net/cdn/medias/covers/1/20-khac_cover_list.jpg" data-classname="cover" class="lazyimg"></div></div>
<div class="col-list-info"><div><span class="glyphicon glyphicon-book"></span><h3 class="truyen-title" itemprop="name"><a href="https://truyenfullmoi.net/truyen-khac.20/" title="Truyện Khác" itemprop="url">Truyện Khác</a></h3></div>
<div class="info"><div>500 chương</div></div>
</div></div>
<div class="category-item"><a href="https://truyenfullmoi.net/truyen-tien-hiep/" title="Truyện Tiên Hiệp">Tiên Hiệp</a>
<a href="https://truyenfullmoi.net/truyen-ngon-tinh/" title="Truyện Ngôn Tình">Ngôn Tình</a>
<a href="https://truyenfullmoi.net/truyen-hot/" title="Truyện Hot">Truyện Hot</a></div>
''';

  const detailPage = '''
<div><h1><a href="https://truyenfullmoi.net/enigma.13/" title="Enigma Nhất Quyết" itemprop="item"><span itemprop="name">Enigma Nhất Quyết</span></a></h1></div>
<div class="info">
<div><h3>Tác giả:</h3><a itemprop="author" rel="tag" href="https://truyenfullmoi.net/tac-gia/vi-nac-thoi-khong/" title="Vi Nặc Thời Không">Vi Nặc Thời Không</a></div>
<div><h3>Thể loại:</h3><a href="https://truyenfullmoi.net/truyen-do-thi/" itemprop="genre" rel="tag" title="Đô Thị">Đô Thị</a>, <a href="https://truyenfullmoi.net/truyen-nguoc/" itemprop="genre" rel="tag" title="Ngược">Ngược</a></div>
<div><h3>Trạng thái:</h3><span class="text-success">Full</span></div>
</div>
<div class="desc-text"><p>Tóm tắt truyện Enigma.</p></div>
<div id="list-chapter">
<div class="row"><ul class="list-chapter">
<li><span class="glyphicon glyphicon-certificate"></span><a rel="nofollow" href="https://truyenfullmoi.net/enigma/chuong-2.html" title="Enigma Nhất Quyết - Chương 2: Người Bạn">Chương 2</a></li>
<li><span class="glyphicon glyphicon-certificate"></span><a rel="nofollow" href="https://truyenfullmoi.net/enigma/chuong-1.html" title="Enigma Nhất Quyết - Chương 1: Sở Dật">Chương 1</a></li>
</ul></div>
</div>
''';

  const chapterPage = '''
<h2><a class="chapter-title" href="https://truyenfullmoi.net/enigma/chuong-1.html" title="Enigma Nhất Quyết - Chương 1: Sở Dật"><span class="chapter-text"><span>Chương </span></span>1: Sở Dật</a></h2>
<div id="chapter-c" class="chapter-c">"Vù...vù...!!"<br><br>Một chiếc xe ô tô màu đen lao vút qua.<br><br>Nước bùn văng lên.<br><div class="ads"><ins class="adsbygoogle" data-slot="x"></ins></div><br>Anh đứng dậy.<br><br>truyen full, truyenfull, truyenfullvn<br><br>truyenfull,truyenfulmoil.com<br><br></div>
<div class="col-truyen-main"><div class="truyen-nav">
<a href="javascript:void(0)" title="Không có chương trước" id="prev_chap">Trước</a>
<a href="https://truyenfullmoi.net/enigma/chuong-2.html" title="Chương 2" id="next_chap">Sau</a>
</div></div>
''';

  setUp(() {
    calls.clear();
    backend = TruyenFullMoiBackend(
      site: kTruyenFullMoiSite,
      client: MockClient((req) async {
        calls.add(req);
        http.Response html(String body) => http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
        final path = req.url.path;
        if (path.endsWith('/chuong-1.html')) return html(chapterPage);
        if (path == '/enigma.13/' || path == '/enigma.13') {
          return html(detailPage);
        }
        return html(listPage);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('fetchStories: GET list theo sort, bóc item danh sách', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(2));
    expect(stories.first.id, 'enigma.13');
    expect(stories.first.name, 'Enigma Nhất Quyết');
    expect(stories.first.chapterCount, 2043);
    expect(calls.last.url.path, '/truyen-moi-cap-nhat/');
  });

  test('fetchStories: chọn thể loại -> GET /truyen-{slug}/', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'tien-hiep',
          name: 'Tiên Hiệp',
          slug: 'tien-hiep',
        ),
      ),
    );
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/truyen-tien-hiep/');
  });

  test('searchStories: GET /tim-kiem?tukhoa=', () async {
    final stories = await backend.searchStories('enigma');
    expect(stories, hasLength(2));
    expect(calls.last.url.path, '/tim-kiem/');
    expect(calls.last.url.queryParameters['tukhoa'], 'enigma');
  });

  test('fetchStoryDetail: GET /{id}, bóc chi tiết', () async {
    final story = await backend.fetchStoryDetail('enigma.13');
    expect(story.name, 'Enigma Nhất Quyết');
    expect(story.author, 'Vi Nặc Thời Không');
    expect(story.authorId, 'vi-nac-thoi-khong');
    expect(story.statusName, 'Full');
    expect(story.genres, containsAll(['Đô Thị', 'Ngược']));
    expect(story.synopsis, contains('Enigma'));
    expect(calls.last.url.path, '/enigma.13');
  });

  test(
    'fetchChapters: lọc ads/không nhầm truyện khác, giữ thứ tự HTML',
    () async {
      final chapters = await backend.fetchChapters('enigma.13');
      expect(chapters, hasLength(2));
      expect(chapters.first.id, 'enigma/chuong-1');
      expect(chapters.first.index, 1);
      expect(chapters.first.name, 'Chương 1: Sở Dật');
    },
  );

  test(
    'fetchChapterContent: GET /{slug}/chuong-{n}.html, bỏ ads + spam',
    () async {
      final cc = await backend.fetchChapterContent('enigma/chuong-1');
      expect(cc.bookId, 'enigma');
      expect(cc.name, 'Chương 1: Sở Dật');
      // Ads + tên chương lặp lại đầu trang + keyword spam đều bị lọc.
      expect(cc.paragraphs, [
        '"Vù...vù...!!"',
        'Một chiếc xe ô tô màu đen lao vút qua.',
        'Nước bùn văng lên.',
        'Anh đứng dậy.',
      ]);
      expect(cc.prevId, isNull);
      expect(cc.nextId, 'enigma/chuong-2');
      expect(calls.last.url.path, '/enigma/chuong-1.html');
    },
  );

  test(
    'fetchCategories: bóc thể loại từ trang chủ, bỏ mục danh sách',
    () async {
      final cats = await backend.fetchCategories();
      expect(cats.map((c) => c.id), containsAll(['tien-hiep', 'ngon-tinh']));
      expect(cats.map((c) => c.id), isNot(contains('hot')));
    },
  );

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
