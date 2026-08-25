import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyenfullz/truyenfullz_mapper.dart';
import 'package:metruyen_moi/services/sources/truyenfullz/truyenfullz_parser.dart';

/// Fixture cắt từ `truyenfullz.com` `2026-08-17`. Site đổi giao diện là mấy
/// ca này đỏ trước.
void main() {
  const parser = TruyenFullzParser();
  const map = TruyenFullzMapper();

  const gridItem = '''
<div class="story-item">
  <a href="https://truyenfullz.com/truyen/gui-anh-lich-bay-cua-nguoi-trong-mong-free" class="d-block text-decoration-none">
    <div class="story-item__image"><img src="https://trfullz.8cache.com/images/a.webp" alt="x" class="img-fluid" width="150" height="200"></div>
    <h3 class="story-item__name text-one-row story-name ">Gửi Anh Lịch Bay Của Người Trong Mộng</h3>
    <div class="list-badge"><span class="story-item__badge badge text-bg-secondary me-1 mb-1">8</span><span class="story-item__badge badge text-bg-primary me-1">Hoàn</span></div>
  </a>
</div>
''';

  test('gridStories: bóc mục danh sách /tat-ca', () {
    final stories = map.stories(parser.gridStories(gridItem));
    expect(stories, hasLength(1));
    final s = stories.first;
    expect(s.id, 'gui-anh-lich-bay-cua-nguoi-trong-mong-free');
    expect(s.name, 'Gửi Anh Lịch Bay Của Người Trong Mộng');
    expect(s.chapterCount, 8);
    expect(s.latestIndex, 8);
    expect(s.statusName, 'Hoàn');
    expect(s.poster.url, 'https://trfullz.8cache.com/images/a.webp');
  });

  const searchItem = '''
<div class="story-item-list d-flex align-items-center position-relative mb-2">
  <a href="https://truyenfullz.com/truyen/yeu-em-thien-truong-dia-cuu" class="d-block story-item-list__image mb-1 me-3">
    <img src="https://trfullz.8cache.com/images/s.jpg" alt="Yêu Em Thiên Trường Địa Cửu" class="img-fluid w-100"></a>
  <div class="story-info d-flex justify-content-between align-items-start flex-wrap">
    <div class="d-flex flex-column">
      <div class="d-flex align-items-center mb-2 flex-wrap">
        <h3 class="fs-6 story-item-list__name fw-bold text-center mb-0 me-3 d-flex align-items-center">
          <a href="https://truyenfullz.com/truyen/yeu-em-thien-truong-dia-cuu" class="d-block text-decoration-none text-dark mb-0 story-name ">Yêu Em Thiên Trường Địa Cửu</a>
        </h3>
        <span class="me-1 story-item__badge badge text-bg-success">Hoàn</span>
      </div>
      <span class="text-secondary"><i class="fa-solid fa-pencil"></i><a href="https://truyenfullz.com/tac-gia/cu-tieu-diec" class="hover-title text-decoration-none text-dark author-name">Cư Tiểu Diệc</a></span>
    </div>
  </div>
</div>
''';

  test('searchStories: bóc mục tìm kiếm giàu hơn', () {
    final stories = map.stories(parser.searchStories(searchItem));
    expect(stories, hasLength(1));
    final s = stories.first;
    expect(s.id, 'yeu-em-thien-truong-dia-cuu');
    expect(s.name, 'Yêu Em Thiên Trường Địa Cửu');
    expect(s.author, 'Cư Tiểu Diệc');
    expect(s.statusName, 'Hoàn');
  });

  const detail = '''
<meta property="og:title" content="10 Năm Bước Lên Phượng Vị - Truyenfullz.com">
<meta property="og:image" content="https://trfullz.8cache.com/images/c.webp">
<div class="story-detail__top--image"><img src="https://trfullz.8cache.com/images/c.webp" alt="" class="img-fluid w-100"></div>
<div class="story-detail__top--desc px-3"><p>Đoạn mở đầu câu chuyện.</p><p>Đoạn hai của synopsis.</p></div>
<div class="story-detail__bottom--info">
  <p class="mb-1"><strong>Tác giả:</strong><a href="https://truyenfullz.com/tac-gia/khuyet-danh" class="text-decoration-none text-dark hover-title">Khuyết Danh</a></p>
  <div class="d-flex align-items-center mb-1 flex-wrap"><strong class="me-1">Thể loại:</strong></div>
  <div class="d-flex align-items-center flex-wrap"><a href="https://truyenfullz.com/the-loai/co-dai">Cổ Đại</a><a href="https://truyenfullz.com/the-loai/cung-dau">Cung Đấu</a></div>
  <p class="mb-1"><strong>Số chương đã ra:</strong><span>19</span></p>
  <p class="mb-1"><strong>Trạng thái:</strong><span class="text-info">Hoàn thành</span></p>
</div>
<button class="btn btn-sm btn-bookmark d-none" data-story-id="7748" data-chapter-id="835231"></button>
<div class="story-detail__top--info mt-2"><div class="pt-2 px-3 pb-3">Lượt xem: <b>44</b></div></div>
<div class="rate-story__value"><span class="ratingValue">8</span></div>
<div class="story-detail__list-chapter--list">
  <div class="col-12 col-sm-6 col-lg-6 story-detail__list-chapter--list__item"><ul>
    <li data-chuong="1: "><a href="https://truyenfullz.com/truyen/10-nam-buoc-len-phuong-vi-free/chuong-1" class="text-decoration-none text-dark hover-title">Chương 1</a></li>
    <li data-chuong="2: "><a href="https://truyenfullz.com/truyen/10-nam-buoc-len-phuong-vi-free/chuong-2" class="text-decoration-none text-dark hover-title">Chương 2</a></li>
  </ul></div>
</div>
''';

  test('story detail: bóc tên/tác giả/genre/status/stats/synopsis', () {
    final s = map.story(parser.story(detail, fallbackId: 'x'));
    expect(s.id, '10-nam-buoc-len-phuong-vi-free');
    expect(s.name, '10 Năm Bước Lên Phượng Vị');
    expect(s.author, 'Khuyết Danh');
    expect(s.authorId, 'khuyet-danh');
    expect(s.genres, ['co-dai', 'cung-dau']);
    expect(s.statusName, 'Hoàn thành');
    expect(s.chapterCount, 19);
    expect(s.latestIndex, 2);
    expect(s.viewCount, 44);
    expect(s.reviewScore, 4.0); // 8/10 -> 4/5
    expect(s.synopsis, 'Đoạn mở đầu câu chuyện.\nĐoạn hai của synopsis.');
    expect(s.poster.url, 'https://trfullz.8cache.com/images/c.webp');
  });

  test('chapters: id `{slug}/{n}`, index từ data-chuong', () {
    final chaps = map.chapters(parser.chapters(detail, storyId: 'the-slug'));
    expect(chaps, hasLength(2));
    expect(chaps.first.id, 'the-slug/1');
    expect(chaps.first.index, 1);
    expect(chaps.first.name, 'Chương 1');
  });

  // Có thẻ `et_ads_chapter_top` + CSS nói "chapter-content" chèn trước article —
  // parser phải bóc thẳng `<article>`, không lọt vào ad/CSS (regression: lỗi cũ
  // cắt mất article vì regex bóc sai tầng div).
  const chapterPage = '''
<title>10 Năm Bước Lên Phượng Vị Chương 9 - Truyenfullz.com</title>
<style>.chapter-content, .chapter-content p { user-select: none; }</style>
<div class="chapter-content mb-3">
  <div id="et_ads_chapter_top"></div>
  <div class="content-chapter"><article>
    <p>Minh Huy nghe thấy có người chống lưng.</p>
    <p>“Đồ phụ hoàng ban cho nó.”</p>
  </article></div>
  <div id="et_ads_chapter_bottom"></div>
</div>
<a href="https://truyenfullz.com/truyen/slug/chuong-8" title="Chương trước">Chương trước</a>
<a href="https://truyenfullz.com/truyen/slug/chuong-10" title="Chương tiếp">Chương tiếp</a>
''';

  test('chapterContent: bóc đoạn văn + prev/next', () {
    final cc = map.chapterContent(
      parser.chapterContent(chapterPage, storyId: 'slug')..['id'] = 'slug/9',
      fallbackId: 'slug/9',
    );
    expect(cc.name, '10 Năm Bước Lên Phượng Vị Chương 9');
    expect(cc.index, 9);
    expect(cc.paragraphs, [
      'Minh Huy nghe thấy có người chống lưng.',
      '“Đồ phụ hoàng ban cho nó.”',
    ]);
    expect(cc.prevId, 'slug/8');
    expect(cc.nextId, 'slug/10');
  });

  test('categories: bóc menu thể loại', () {
    const home = '''
<a href="https://truyenfullz.com/the-loai/do-thi">Đô Thị</a>
<a href="https://truyenfullz.com/the-loai/linh-di">Linh Dị</a>
''';
    final cats = map.categories(parser.categories(home));
    expect(cats, hasLength(2));
    expect(cats.first.id, 'do-thi');
    expect(cats.first.name, 'Đô Thị');
  });
}
