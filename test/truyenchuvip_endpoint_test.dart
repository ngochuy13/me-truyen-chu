import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyenchuvip/truyenchuvip_backend.dart';
import 'package:metruyen_moi/services/sources/truyenchuvip/truyenchuvip_site.dart';

/// Endpoint test cho nguồn **Truyện Chữ Vip** (`truyenchuvip.com`) — MockClient
/// trả HTML theo khuôn đã khảo sát live:
/// - Danh sách: `<a href=".../{slug}/"><h5 class="post-title">{tên}</h5></a>`
///   + ảnh bìa trong `.box-image`.
/// - Chi tiết: `Tác giả`, `Thể loại`, `Trạng thái` `.completed`, `.post_excerpt`.
/// - Chương: `<a href=".../{slug}-{n}/"><h5 class="post-title">Chương {n}</h5></a>`.
/// - Nội dung: `<div class="single-content">` chứa `<p>` (đoạn đầu là tiêu đề).
void main() {
  late TruyenChuVipBackend backend;
  final calls = <http.Request>[];

  const cover = 'https://truyenchuvip.s3.amazonaws.com/1485/Dao-tinh.jpg';
  const listPage =
      '''
<div class="row">
<div class="post-item">
<div class="box-image"><a href="https://truyenchuvip.com/dao-tinh/"><img src="$cover"></a></div>
<div class="box-text"><a href="https://truyenchuvip.com/dao-tinh/"><h5 class="post-title">Đạo Tình</h5></a></div>
</div>
<div class="post-item">
<div class="box-image"><a href="https://truyenchuvip.com/rat-yeu-em/"><img src="$cover"></a></div>
<div class="box-text"><a href="https://truyenchuvip.com/rat-yeu-em/"><h5 class="post-title">Rất Yêu Em</h5></a></div>
</div>
</div>
<a href="https://truyenchuvip.com/category/ngon-tinh-do-thi/">Đô Thị</a>
<a href="https://truyenchuvip.com/category/dam-my/">Đam Mỹ</a>
''';

  const detailPage =
      '''
<html><head><title>Đạo Tình | Truyện Chữ Vip</title></head>
<body>
<div class="article-inner">
<div class="entry-content single-page pb-0">
<div class="box-contain-single row box-post-info">
<div class="col"><div class="box-image"><img src="$cover"></div></div>
<div class="col">
<ul>
<li><i class="fa-light fa-user"></i> <span>Tác giả: Chu Ngọc</span></li>
<li><i class="fa-light fa-tag"></i> <span>Thể loại: Đô Thị, Hành động, Ngôn Tình</span></li>
<li><i class="fa fa-light fa-circle-info"></i> <span>Trạng thái:</span> <span class="completed">Hoàn thành</span></li>
</ul>
</div>
</div>
<div class="danh-sach-chuong">
<div class="row">
<div class="post-item">
<div class="box-text"><a href="https://truyenchuvip.com/dao-tinh-1/"><h5 class="post-title">Chương 1: Ăn trộm</h5></a></div>
</div>
<div class="post-item">
<div class="box-text"><a href="https://truyenchuvip.com/dao-tinh-5/"><h5 class="post-title">Chương 5</h5></a></div>
</div>
</div>
</div>
<h1 class="post-title">Đạo Tình</h1>
<div class="post_excerpt"><p>Nàng là một trong những tên trộm kỳ tài nhất.</p></div>
</div>
</div>
</body></html>
''';

  const chapterPage = '''
<html><head><title>dao-tinh-1 | Truyện Chữ Vip</title></head>
<body>
<div class="entry-content single-page single-chapter">
<div id="chapter-reading-content"><div class="single-content">
<p>Chương 1: Ăn trộm</p>
<p>Ding dong, chuông đồng hồ buổi sáng điểm chín tiếng.</p>
<p>Một bàn tay ngọc ngà thò vào bên trong nhấc miếng ngọc.</p>
</div></div>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = TruyenChuVipBackend(
      site: kTruyenChuVipSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path == '/dao-tinh/dao-tinh-1' || path == '/dao-tinh-1') {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path == '/dao-tinh') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/category/ngon-tinh-do-thi') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/' || path == '') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyenchuvip'));
  });

  test('browse home/category reads cards', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'dao-tinh');
    expect(stories.first.name, 'Đạo Tình');
    expect(stories.first.poster.url, isNotEmpty);

    final viaGenre = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'ngon-tinh-do-thi',
          name: 'Đô Thị',
          slug: 'ngon-tinh-do-thi',
        ),
      ),
    );
    expect(viaGenre, isNotEmpty);
  });

  test('categories parse /category/ (bỏ nhóm quản trị)', () async {
    final cats = await backend.fetchCategories();
    final names = cats.map((c) => c.name).toList();
    expect(names, contains('Đô Thị'));
    expect(names, contains('Đam Mỹ'));
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail('dao-tinh');
    expect(detail.name, 'Đạo Tình');
    expect(detail.author, 'Chu Ngọc');
    expect(detail.statusName, 'Hoàn thành');
    expect(detail.genres, contains('Đô Thị'));
    expect(detail.synopsis, contains('tên trộm'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 5, reason: 'danh sách chương sắp giảm dần');
    expect(chapters.last.id, 'dao-tinh/dao-tinh-1');

    final content = await backend.fetchChapterContent(chapters.last.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('chuông đồng hồ'));
    expect(
      content.paragraphs,
      isNot(contains(contains('Chương 1:'))),
      reason: 'đoạn tiêu đề chương bị bỏ',
    );
  });
}
