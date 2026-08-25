import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/ztruyen/ztruyen_backend.dart';
import 'package:metruyen_moi/services/sources/ztruyen/ztruyen_site.dart';

/// Endpoint test cho nguồn **ZTruyen** (`ztruyen.vn`) — MockClient trả HTML đúng
/// theo khuôn đã khảo sát live (WordPress theme `truyenbiz`):
/// - Home `/?paged=`: `a.story-card-item` + `.story-title-main a` +
///   `.latest-chap-grid` (số chương).
/// - Thể loại `/{genre}/page/{n}/`: bài `hentry` với `h3.card-title a`,
///   `span.author`, `fa-eye .stat` (lượt xem).
/// - Chi tiết `/{slug}/`: `.meta-label`/`.meta-value`, `#chap-section
///   [data-post]`, `var StoryAjax`, `#story-desc`.
/// - Chương: POST `admin-ajax.php` action `theme_get_chaps` trả JSON
///   `{data:{html}}` gồm `.chap-item > a.chap-link`; trang nội dung
///   `#chap-content-box`.
void main() {
  late ZtruyenBackend backend;
  final calls = <http.Request>[];

  const base = 'https://ztruyen.vn';
  const homeHtml =
      '''
<html><head><title>ZTruyen - Đọc Truyện Chữ Online</title></head>
<body>
<ul class="uk-navbar-nav">
<li><a href="$base/the-loai/">Thể Loại</a>
<div>
<div><ul class="uk-nav uk-navbar-dropdown-nav"><li><a href="$base/tien-hiep/">Tiên Hiệp</a></li><li><a href="$base/kiem-hiep/">Kiếm Hiệp</a></li><li><a href="$base/co-dai/">Cổ Đại</a></li></ul></div>
<div><ul class="uk-nav uk-navbar-dropdown-nav"><li><a href="$base/ngon-tinh/">Ngôn Tình</a></li><li><a href="$base/truyen-teen/">Truyện Teen</a></li></ul></div>
</div>
</li>
</ul>
<ul class="uk-grid">
<li>
<a href="$base/yeu-em-nhieu-den-the/" class="uk-link-reset story-card-item">
<img src="$base/wp-content/uploads/2025/10/yeu-em-nhieu-den-the.jpg" alt="Yêu Em Nhiều">
<span class="uk-text-small"><i class="fa-solid fa-eye"></i> 4,7K</span>
</a>
<div class="story-card-content">
<h3 class="story-title-main"><a href="$base/yeu-em-nhieu-den-the/">Yêu Em Nhiều Đến Thế</a></h3>
<a class="latest-chap-grid uk-text-truncate" href="$base/yeu-em-nhieu-den-the/yeu-em-nhieu-den-the-chuong-103-ngoai-truyen/">Chương 103</a>
</div>
</li>
<li>
<a href="$base/vong-uu-co/" class="uk-link-reset story-card-item">
<img src="$base/wp-content/uploads/2026/03/vong-uu-co.jpg">
<span class="uk-text-small"><i class="fa-solid fa-eye"></i> 197</span>
</a>
<div class="story-card-content">
<h3 class="story-title-main"><a href="$base/vong-uu-co/">Vong Ưu Cổ</a></h3>
<a class="latest-chap-grid uk-text-truncate" href="$base/vong-uu-co/vong-uu-co-chuong-7/">Chương 7</a>
</div>
</li>
</ul>
</body></html>
''';

  const genreHtml =
      '''
<html><head><title>Cổ Đại - ZTruyen</title></head>
<body>
<article class="card-item uk-card hentry">
<div class="uk-grid-small">
<a class="thumb" href="$base/vong-uu-co/"><img src="$base/wp-content/uploads/2026/03/vong-uu-co.jpg"><div class="card-stats"><span class="stat"><i class="fa-solid fa-eye"></i> 197</span></div></a>
<div class="card-right">
<h3 class="uk-margin-small-bottom card-title"><a class="uk-link-reset" href="$base/vong-uu-co/">Vong Ưu Cổ</a></h3>
<div class="meta-author"><span class="author"><a class="uk-text-primary" href="$base/tac-gia/mat-thi-quang/">Mạt Thế</a></span></div>
</div>
</div>
</article>
<article class="card-item uk-card hentry">
<div class="uk-grid-small">
<a class="thumb" href="$base/ai-bao-nu-nhi-khong-lam-nen-viec-lon/"><img src="$base/wp-content/uploads/2026/01/ai-bao-nu-nhi.jpg"><div class="card-stats"><span class="stat"><i class="fa-solid fa-eye"></i> 1,5K</span></div></a>
<div class="card-right">
<h3 class="uk-margin-small-bottom card-title"><a class="uk-link-reset" href="$base/ai-bao-nu-nhi-khong-lam-nen-viec-lon/">Ai Bảo Nữ Nhi Không Làm Nên Việc Lớn</a></h3>
</div>
</div>
</article>
</body></html>
''';

  const detailHtml =
      '''
<html><head><title>Yêu Em Nhiều Đến Thế - ztruyen</title></head>
<body>
<div class="story-infor">
<h1>Yêu Em Nhiều Đến Thế</h1>
<ul class="story-meta">
<li><span class="meta-label">Thể loại</span><span class="meta-value"><a class="chip chip-outline" href="$base/ngon-tinh/">Ngôn Tình</a> <a class="chip chip-outline" href="$base/truyen-teen/">Truyện Teen</a></span></li>
<li><span class="meta-label">Tác giả</span><span class="meta-value"><a href="$base/tac-gia/bielo-25/">Bielo_25</a></span></li>
<li><span class="meta-label">Lượt xem</span><span class="meta-value">4,7K</span></li>
<li><span class="meta-label">Trạng thái</span><span class="meta-value"><a href="$base/dang-cap-nhat/">Đang cập nhật</a></span></li>
</ul>
</div>
<div class="desc-inner clamp" id="story-desc"><p class="intro">Truyện mới Yêu Em Nhiều Đến Thế vừa được dịch.</p></div>
<div class="chap-card" id="chap-section" data-post="124879">
<div class="chap-toolbar"></div>
</div>
<script id="story-ajax">
var StoryAjax = {"url":"$base/wp-admin/admin-ajax.php","nonce":"9422bc9be6","perPage":"52","storyId":"124879"};
</script>
</body></html>
''';

  final ajaxHtml =
      '''
<li class="chap-item"><a class="chap-link" href="$base/yeu-em-nhieu-den-the/yeu-em-nhieu-den-the-chuong-103/">Chương 103: Ngoại truyện</a></li>
<li class="chap-item"><a class="chap-link" href="$base/yeu-em-nhieu-den-the/yeu-em-nhieu-den-the-chuong-2/">Chương 2</a></li>
<li class="chap-item"><a class="chap-link" href="$base/yeu-em-nhieu-den-the/yeu-em-nhieu-den-the-chuong-1/">Chương 1</a></li>
'''; // href tuyệt đối như site thật -> backend rút về path.

  const chapterHtml = '''
<html><head><title>Yêu Em Nhiều Đến Thế - Chương 103 - ztruyen</title></head>
<body>
<div class="chap-title"><h1>Chương 103: Ngoại truyện</h1></div>
<div id="chap-content-box" class="chap-content">
<p>Điện thoại đổ chuông, Lý Thất Dạ nhấc máy.</p>
<p>Vừa nhấc máy, bên kia đã là một tràng chửi dữ dội.</p>
<p>Hắn gác máy, bước về phía cửa sổ.</p>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = ZtruyenBackend(
      site: kZtruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        final headers = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path;
        // POST ajax lấy danh sách chương.
        if (req.method == 'POST' && path.endsWith('admin-ajax.php')) {
          final body = req.body;
          expect(body, contains('action=theme_get_chaps'));
          expect(body, contains('post_id=124879'));
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'html': ajaxHtml, 'has_more': false},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/') {
          // Home không có ?s= trả card-list, có ?s= trả kết quả tìm kiếm
          // (khuôn card-title).
          if (req.url.queryParameters.containsKey('s')) {
            return http.Response(genreHtml, 200, headers: headers);
          }
          return http.Response(homeHtml, 200, headers: headers);
        }
        if (path.startsWith('/ngon-tinh') ||
            path.startsWith('/tien-hiep') ||
            path.startsWith('/co-dai') ||
            path.startsWith('/the-loai/')) {
          return http.Response(genreHtml, 200, headers: headers);
        }
        if (path.contains('chuong-')) {
          return http.Response(chapterHtml, 200, headers: headers);
        }
        if (path.startsWith('/')) {
          return http.Response(detailHtml, 200, headers: headers);
        }
        return http.Response('not found', 404, headers: headers);
      }),
    );
  });

  test('categories parsed from home nav', () async {
    final cats = await backend.fetchCategories();
    expect(cats, isNotEmpty);
    final names = cats.map((c) => c.name).toList();
    expect(names, contains('Tiên Hiệp'));
    expect(names, contains('Kiếm Hiệp'));
    expect(names, isNot(contains('Tác Giả')));
    expect(names, isNot(contains('Chính Sách')));
  });

  test('browse home uses ?paged and reads story-card-item', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(calls.first.url.path, '/');
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'yeu-em-nhieu-den-the');
    expect(stories.first.name, 'Yêu Em Nhiều Đến Thế');
    expect(stories.first.latestIndex, 103);
    expect(stories.first.poster.url, isNotEmpty);
  });

  test('browse genre uses genre page cards (author + views)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'co-dai', name: 'Cổ Đại', slug: 'co-dai'),
      ),
    );
    expect(calls.first.url.path, '/co-dai');
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'vong-uu-co');
    expect(stories.first.author, 'Mạt Thế');
    expect(stories.first.viewCount, 197);
  });

  test('browse genre page 2 uses /page/2', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'co-dai', name: 'Cổ Đại', slug: 'co-dai'),
      ),
      page: 2,
    );
    expect(calls.first.url.path, '/co-dai/page/2');
  });

  test('detail -> ajax chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('yeu-em-nhieu-den-the');
    expect(detail.id, 'yeu-em-nhieu-den-the');
    expect(detail.name, 'Yêu Em Nhiều Đến Thế');
    expect(detail.author, 'Bielo_25');
    expect(detail.statusName, 'Đang ra');
    expect(detail.genres, contains('Ngôn Tình'));
    expect(detail.viewCount, greaterThan(0));
    expect(detail.synopsis, contains('Yêu Em Nhiều'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(
      chapters.first.id,
      'yeu-em-nhieu-den-the/yeu-em-nhieu-den-the-chuong-1/',
    );

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Điện thoại đổ chuông'));
  });

  test('search hits homepage with ?s=', () async {
    final results = await backend.searchStories('vong uu co');
    expect(calls.first.url.path, '/');
    expect(calls.first.url.queryParameters['s'], 'vong uu co');
    expect(results, isNotEmpty);
  });
}
