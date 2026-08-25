import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/rungtruyen/rungtruyen_backend.dart';
import 'package:metruyen_moi/services/sources/rungtruyen/rungtruyen_site.dart';

/// Endpoint test cho nguồn **Rừng Truyện** (`rungtruyen.com`) — MockClient trả
/// HTML theo khuôn đã khảo sát live:
/// - Danh sách: `.category-item` với `.category-title`, `.category-author`,
///   `.status-label complete|ongoing`, ảnh trong `.thumbnail-container`.
/// - Chi tiết: `<h1 class="page-title dmctitle">Truyện: ... | Tác giả: ...`,
///   ảnh `.category-thumbnail`, cốt truyện `.archive-description`.
/// - Chương: `<h2 class="entry-title"><a href=".../chuong-{n}-{slug}/">`.
/// - Nội dung: sau nút "Xem danh sách chương" tới link nhóm Facebook.
void main() {
  late RungTruyenBackend backend;
  final calls = <http.Request>[];

  const cover =
      'https://rungtruyen.com/wp-content/uploads/2025/12/hon-sac-du-nghien-scaled.jpg';

  const listPage =
      '''
<div class="category-grid">
<div class="category-item">
<div class="thumbnail-container">
<a href="https://rungtruyen.com/category/ngon-tinh/hon-sac-du-nghien/"><img src="$cover" alt="Hôn Sắc Dụ Nghiện"></a>
<span class="status-label complete">Hoàn thành</span>
</div>
<h3 class="category-title"><a href="https://rungtruyen.com/category/ngon-tinh/hon-sac-du-nghien/">Hôn Sắc Dụ Nghiện</a></h3>
<p class="category-author"><strong>Tác giả:</strong> Đạm Nguyệt Tân Lương</p>
</div>
<div class="category-item">
<div class="thumbnail-container">
<a href="https://rungtruyen.com/category/ngon-tinh/mac-nhien-dan-thanh/"><img src="$cover" alt="Mặc Nhiên Đan Thanh"></a>
<span class="status-label ongoing">Đang ra</span>
</div>
<h3 class="category-title"><a href="https://rungtruyen.com/category/ngon-tinh/mac-nhien-dan-thanh/">Mặc Nhiên Đan Thanh</a></h3>
<p class="category-author"><strong>Tác giả:</strong> Ám Hương</p>
</div>
</div>
<a href="https://rungtruyen.com/category/ngon-tinh/">Truyện Ngôn Tình</a>
<a href="https://rungtruyen.com/category/tien-hiep/">Tiên Hiệp</a>
''';

  const detailPage =
      '''
<html><head><title>Hôn Sắc Dụ Nghiện</title></head>
<body>
<main id="main"><header class="page-header">
<h1 class="page-title dmctitle">Truyện: Hôn Sắc Dụ Nghiện (Bản Dịch) | Tác giả: Đạm Nguyệt Tân Lương | Đọc miễn phí</h1>
</header>
<div class="category-thumbnail" style="width: 100%;">
<img src="$cover" alt="Hôn Sắc Dụ Nghiện" style="width: 100%; height: auto;" />
</div>
<div class="infotr">
<p><strong>Tác giả:</strong> Đạm Nguyệt Tân Lương</p>
<div class="archive-description">
<p>Giới thiệu:</p> <p>Kết hôn với Giang Mục Trầm suốt hai năm, Tang Hứa trở thành "sao chổi"</p>
</div>
</div>
<div class="post-list">
<article class="whatever">
<h2 class="entry-title"><a href="https://rungtruyen.com/chuong-1-chuyen-nay-chong-co-biet-khong/" rel="bookmark">Chương 1: Chuyện này, chồng cô biết không?</a></h2>
</article>
<article class="whatever">
<h2 class="entry-title"><a href="https://rungtruyen.com/chuong-5-do-dan-ong-cho-ma/" rel="bookmark">Chương 5: Đồ đàn ông chó má</a></h2>
</article>
</div>
</main></body></html>
''';

  const chapterPage = '''
<html><head><title>Chương 1: Chuyện này, chồng cô biết không? | Hôn Sắc Dụ Nghiện</title></head>
<body>
<main id="main">
<article class="post type-post">
<header class="entry-header">
<h1 class="entry-title">Chương 1: Chuyện này, chồng cô biết không?</h1>
<div class="metatr"><p><strong>Bộ truyện:</strong> <a href="https://rungtruyen.com/category/ngon-tinh/hon-sac-du-nghien/">Hôn Sắc Dụ Nghiện</a></p></div>
</header>
<div class="entry-content">
<div class="chapter-list-button" style="text-align: center; margin-top: 8px; border: 1px solid gray;">
<a href="..." style="display: inline-block; border: 1px solid gray;"><i class="fas fa-list"></i> Xem danh sách chương</a></div>
<p>Đêm đã khuya, Yến Thời Dư cuối cùng cũng trở về nhà, đi cùng anh còn có Kỷ Thời Thanh.</p>
<p>Vừa bước vào cửa, Kỷ Thời Thanh đã nhìn thấy ngay phần chè đậu hũ đặt trên bàn ăn.</p>
<p><a href="https://www.facebook.com/groups/rungtruyen/" target="_blank">Mời bạn tham gia nhóm Rừng Truyện trên Facebook!</a></p>
</div>
</article>
</main></body></html>
''';

  setUp(() {
    calls.clear();
    backend = RungTruyenBackend(
      site: kRungTruyenSite,
      client: MockClient((req) async {
        calls.add(req);
        const html = {'content-type': 'text/html; charset=utf-8'};
        final path = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (path == '/category/ngon-tinh/hon-sac-du-nghien') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/category/ngon-tinh/hon-sac-du-nghien/page/2') {
          return http.Response(detailPage, 200, headers: html);
        }
        if (path == '/category/ngon-tinh') {
          return http.Response(listPage, 200, headers: html);
        }
        if (path == '/chuong-1-chuyen-nay-chong-co-biet-khong' ||
            path == '/chuong-1-chuyen-nay-chong-co-biet-khong/') {
          return http.Response(chapterPage, 200, headers: html);
        }
        if (path == '/' || path == '') {
          return http.Response(listPage, 200, headers: html);
        }
        return http.Response('not found', 404, headers: html);
      }),
    );
  });

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('rungtruyen'));
  });

  test('browse home/category reads cards (id = genre/story)', () async {
    final stories = await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.latest),
    );
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'ngon-tinh/hon-sac-du-nghien');
    expect(stories.first.name, 'Hôn Sắc Dụ Nghiện');
    expect(stories.first.author, 'Đạm Nguyệt Tân Lương');
    expect(stories.first.poster.url, isNotEmpty);
    expect(stories.first.statusName, 'Hoàn thành');

    final viaGenre = await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(
          id: 'ngon-tinh',
          name: 'Truyện Ngôn Tình',
          slug: 'ngon-tinh',
        ),
      ),
    );
    expect(viaGenre, isNotEmpty);
    expect(viaGenre.first.genres, contains('ngon-tinh'));
  });

  test('categories parse /category/ nav', () async {
    final cats = await backend.fetchCategories();
    final names = cats.map((c) => c.name).toList();
    expect(names, contains('Truyện Ngôn Tình'));
    expect(names, contains('Tiên Hiệp'));
  });

  test('detail -> chapters -> content', () async {
    final detail = await backend.fetchStoryDetail(
      'ngon-tinh/hon-sac-du-nghien',
    );
    expect(detail.name, contains('Hôn Sắc Dụ Nghiện'));
    expect(detail.author, 'Đạm Nguyệt Tân Lương');
    expect(detail.synopsis, contains('Tang Hứa'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 5, reason: 'danh sách chương sắp giảm dần');
    expect(
      chapters.last.id,
      contains('/chuong-1-chuyen-nay-chong-co-biet-khong'),
    );

    final content = await backend.fetchChapterContent(
      'ngon-tinh/hon-sac-du-nghien/chuong-1-chuyen-nay-chong-co-biet-khong',
    );
    expect(content.bookId, 'ngon-tinh/hon-sac-du-nghien');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs.first, contains('Yến Thời Dư'));
    expect(
      content.paragraphs,
      isNot(contains(contains('Facebook'))),
      reason: 'phần donate/footer bị cắt',
    );
  });
}
