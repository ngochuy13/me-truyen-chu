import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/doctruyenvn/doctruyenvn_backend.dart';
import 'package:metruyen_moi/services/sources/doctruyenvn/doctruyenvn_site.dart';

/// Endpoint test cho nguồn **DocTruyenVN** (`doctruyenvn.com`) — site tự dựng
/// (Laravel + Bootstrap 5), render server thuần:
/// - Lướt chung = trang chủ (băng `.list-group-item`); thể loại `/the-loai/`.
/// - Chi tiết `/{slug}/`: `h1.h3`, `#storyDescription`, chỉ số `Số chương`.
/// - Danh sách chương phân trang `?page={n}`, mỗi trang một cửa sổ 20 chương.
/// - Nội dung `/{slug}/chuong-{n}/`: `#chapterContent` thẻ `<p>`.
void main() {
  late DocTruyenVnBackend backend;

  // Home: băng `.list-group-item` (bìa `thumb-img`, tác giả `small.text-muted`,
  // chương mới nhất `/chuong-N`).
  const homePage = '''
<html><body>
<div class="list-group list-group-flush shadow-sm rounded overflow-hidden">
<div class="list-group-item d-flex align-items-center py-3 bg-white gap-3">
<a href="https://doctruyenvn.com/trong-sinh-thap-nien-80-my-mao-nhu-hoa">
<img src="https://doctruyenvn.com/storage/story/40000/cover.jpg" alt="Trọng Sinh" class="thumb-img">
</a>
<div class="flex-grow-1">
<h4 class="h6 mb-1 fw-bold text-limit-1">
<a href="https://doctruyenvn.com/trong-sinh-thap-nien-80-my-mao-nhu-hoa" class="text-decoration-none text-dark">Trọng Sinh Thập Niên 80: Mỹ Mạo Như Hoa</a>
<a href="https://doctruyenvn.com/the-loai/ngon-tinh" class="badge bg-light text-secondary border ms-2 text-decoration-none">Ngôn Tình</a>
</h4>
<a href="https://doctruyenvn.com/tac-gia/khuyet-danh" class="small text-muted d-block">Tác giả: Khuyết Danh</a>
</div>
<div class="text-end flex-shrink-0">
<a href="https://doctruyenvn.com/trong-sinh-thap-nien-80-my-mao-nhu-hoa/chuong-482" class="text-decoration-none primary-color fw-semibold d-block small">Chương 482</a>
</div>
</div>
</div>
</body></html>
''';

  // Category: cùng khuôn `.list-group-item`.
  const catPage = homePage;

  // Detail: thông tin đầy đủ + cửa sổ chương + phân trang.
  const detailPage = '''
<html><body>
<h1 class="h3 fw-bold mb-3">Lộc đỉnh ký</h1>
<div class="story-meta mb-3">
<div class="position-relative overflow-hidden rounded shadow-sm" style="max-width: 220px; margin: 0 auto;">
<img src="https://doctruyenvn.com/storage/story/39000/cover.webp?v=1" itemprop="image">
</div>
<p class="mb-2"><strong>Tác giả:</strong> <a href="https://doctruyenvn.com/tac-gia/kim-dung" class="text-decoration-none text-dark">Kim Dung</a></p>
<p class="mb-2"><strong>Thể loại:</strong> <a href="https://doctruyenvn.com/the-loai/kim-dung" class="badge bg-light text-dark border me-1">Kim Dung</a><a href="https://doctruyenvn.com/the-loai/kiem-hiep" class="badge bg-light text-dark border me-1">Kiếm Hiệp</a></p>
<p class="mb-2"><strong>Tình trạng:</strong> <span class="fw-bold">Hoàn thành</span></p>
<p class="mb-2"><strong>Số chương:</strong> 51 chương</p>
</div>
<h4 class="h5 fw-bold text-uppercase m-0"><i class="bi bi-journal-list me-2"></i>Danh sách chương</h4>
<div class="row row-cols-1 row-cols-sm-2 g-2">
<div class="col"><a href="https://doctruyenvn.com/loc-dinh-ky/chuong-1" class="text-decoration-none text-dark d-block p-2 border-bottom border-light text-truncate-1 hover-chapter"><i class="bi bi-chevron-right text-muted me-1 small"></i> Chương 1: Lời người dịch </a></div>
<div class="col"><a href="https://doctruyenvn.com/loc-dinh-ky/chuong-2" class="text-decoration-none text-dark d-block p-2 border-bottom border-light text-truncate-1 hover-chapter"><i class="bi bi-chevron-right text-muted me-1 small"></i> Chương 2: Hồi 1 </a></div>
</div>
<div class="pagination"><a href="https://doctruyenvn.com/loc-dinh-ky?page=2">2</a><a href="https://doctruyenvn.com/loc-dinh-ky?page=3">3</a></div>
<div id="storyDescription" class="story-summary text-secondary description-content" style="line-height: 1.7; text-align: justify;">Mang nhiều màu sắc riêng biệt so với các bộ kiếm hiệp khác.</div>
</body></html>
''';

  // Trang chương `?page=N` — vẫn kèm thông tin truyện, mang cửa sổ chương tiếp
  // theo. Dựng cửa sổ 20 chương theo trang bằng helper.
  String detailPageN(int page, int first) {
    final buf = StringBuffer(
      '<html><body><h1 class="h3 fw-bold mb-3">Lộc đỉnh ký</h1>'
      '<div class="row row-cols-1 row-cols-sm-2 g-2">',
    );
    for (var n = first; n < first + 20 && n <= 51; n++) {
      buf.write(
        '<div class="col"><a href="https://doctruyenvn.com/loc-dinh-ky/chuong-$n"'
        ' class="text-decoration-none text-dark d-block p-2 border-bottom border-light '
        'text-truncate-1 hover-chapter"><i class="bi bi-chevron-right text-muted me-1 small"></i> '
        'Chương $n: Hồi ${n - 1} </a></div>',
      );
    }
    buf.write('</div><div id="storyDescription">...</div></body></html>');
    return buf.toString();
  }

  const chapterPage = '''
<html><body>
<meta property="og:title" content="Lộc Đỉnh ký Chương 1">
<div id="chapterContent" style="max-width: 800px;">
<p><em>Trong 15 bộ tiểu thuyết võ hiệp của Kim Dung</em>, Lộc Đỉnh Ký là tác phẩm mang nhiều biệt sắc nhất.</p>
<p>Trực tiếp phản ánh đời sống xã hội Trung Hoa.</p>
</div>
</body></html>
''';

  setUp(() {
    backend = DocTruyenVnBackend(
      site: kDocTruyenVnSite,
      client: MockClient((req) async {
        const html = {'content-type': 'text/html; charset=utf-8'};
        final p = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (p == '/storage/story/40000/cover.jpg') {
          return http.Response('not-an-image', 200, headers: html);
        }
        if (req.url.path == '/' || p.isEmpty) {
          return http.Response(homePage, 200, headers: html);
        }
        if (p == '/the-loai/ngon-tinh') {
          return http.Response(catPage, 200, headers: html);
        }
        if (p == '/loc-dinh-ky') {
          final page = int.tryParse(req.url.queryParameters['page'] ?? '') ?? 1;
          if (page > 1) {
            final first = (page - 1) * 20 + 1;
            return http.Response(detailPageN(page, first), 200, headers: html);
          }
          return http.Response(detailPage, 200, headers: html);
        }
        if (p == '/loc-dinh-ky/chuong-1') {
          return http.Response(chapterPage, 200, headers: html);
        }
        return http.Response('<html></html>', 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('doctruyenvn'));
  });

  test('browse & category read home cards', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'trong-sinh-thap-nien-80-my-mao-nhu-hoa');
    expect(stories.first.name, 'Trọng Sinh Thập Niên 80: Mỹ Mạo Như Hoa');
    expect(stories.first.author, contains('Khuyết Danh'));
    expect(stories.first.latestIndex, 482);
    expect(stories.first.poster.url, contains('storage/story'));

    final cat = await backend.fetchStories(
      filter: StoryFilter(
        category: const Category(
          id: 'ngon-tinh',
          name: 'Ngôn Tình',
          slug: 'ngon-tinh',
        ),
      ),
    );
    expect(cat.first.name, contains('Trọng Sinh'));
  });

  test('detail -> chapters (trang) -> content', () async {
    final detail = await backend.fetchStoryDetail('loc-dinh-ky');
    expect(detail.name, contains('Lộc'));
    expect(detail.author, contains('Kim Dung'));
    expect(detail.genres, contains('Kiếm Hiệp'));
    expect(detail.chapterCount, 51);
    expect(detail.synopsis, contains('màu sắc riêng biệt'));
    expect(detail.poster.url, contains('storage/story'));

    final page1 = await backend.fetchChapters(detail.id);
    expect(page1, isNotEmpty);
    expect(page1.first.index, 1);
    expect(page1.first.id, 'loc-dinh-ky/chuong-1');
    expect(page1.first.name, contains('Lời người dịch'));

    final page2 = await backend.fetchChapters(detail.id, page: 2);
    expect(page2.first.index, 21);
    expect(page2.first.id, 'loc-dinh-ky/chuong-21');

    // Modal nhảy chương gộp mọi trang, không trùng, đúng thứ tự.
    final select = await backend.fetchChapterSelectList(detail.id);
    final ids = select.map((e) => e.id).toSet();
    expect(select.length, ids.length, reason: 'không trùng chương');
    expect(select.first.number, 1);
    expect(select.last.number, 51);

    final content = await backend.fetchChapterContent('loc-dinh-ky/chuong-1');
    expect(content.bookId, 'loc-dinh-ky');
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs, hasLength(2));
    expect(content.paragraphs.first, contains('tiểu thuyết võ hiệp'));
  });
}
