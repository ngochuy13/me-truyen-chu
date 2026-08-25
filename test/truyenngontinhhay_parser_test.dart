import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/madara/madara_mapper.dart';
import 'package:metruyen_moi/services/sources/madara/madara_parser.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Nguồn WordPress theme Madara `truyenngontinhhay.net` — dùng chung
/// `MadaraParser` + `MadaraMapper` theo cấu hình riêng: prefix `/truyen/`, genre
/// `/the-loai/`, tác giả `/tac-gia/`, tìm kiếm KHÔNG cần `post_type`. Fixture là
/// HTML thật cắt từ theme wp-manga, lược bớt trường thừa.
void main() {
  const parser = MadaraParser();
  final map = MadaraMapper(baseUrl: kTruyenNgontinhHaySite.baseUrl);

  group('cấu hình site', () {
    test('prefix /truyen/, genre /the-loai/, search không cần post_type', () {
      expect(kTruyenNgontinhHaySite.slugPrefix, 'truyen');
      expect(kTruyenNgontinhHaySite.genreBase, 'the-loai');
      expect(kTruyenNgontinhHaySite.authorBase, 'tac-gia');
      expect(kTruyenNgontinhHaySite.searchNeedsPostType, isFalse);
      expect(
        kTruyenNgontinhHaySite.pathOf('la-phu-nhan-cua-han'),
        'truyen/la-phu-nhan-cua-han/',
      );
    });
  });

  group('stories (home / genre / search)', () {
    test('bóc từng mục — id/slug là slug và gắn bìa theo slug', () {
      const html = '''
<div class="page-item-detail">
  <div class="item-thumb">
    <a href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/">
      <img src="https://truyenngontinhhay.net/wp-content/uploads/c.jpg">
    </a>
  </div>
  <div class="item-summary">
    <div class="post-title"><h3 class="h5"><a href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/">Là Phu Nhân Của Hắn</a></h3></div>
  </div>
</div>
''';
      final story = map.story(parser.stories(html).single);
      expect(story.slug, 'la-phu-nhan-cua-han');
      expect(story.name, 'Là Phu Nhân Của Hắn');
      expect(
        story.poster.url,
        'https://truyenngontinhhay.net/wp-content/uploads/c.jpg',
      );
    });
  });

  group('story (chi tiết)', () {
    test(
      'bóc tên, bìa, tác giả /tac-gia/, thể loại /the-loai/, trạng thái',
      () {
        const html = '''
<html><head><title>Là Phu Nhân Của Hắn - Truyện Ngôn Tình Hay</title></head>
<body>
<div class="profile-manga">
  <div class="post-title item-title"><h1>Là Phu Nhân Của Hắn</h1></div>
  <div class="summary_image">
    <a href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/">
      <img src="https://truyenngontinhhay.net/wp-content/uploads/cover.jpg">
    </a>
  </div>
  <div class="tab-summary">
    <div class="post-content_item">
      <div class="summary-heading"><h5>Status</h5></div>
      <div class="summary-content">Completed</div>
    </div>
    <div class="author-content">
      <a href="https://truyenngontinhhay.net/tac-gia/truc-ngoc/" title="Trúc Ngọc">Trúc Ngọc</a>
    </div>
  </div>
  <div class="genres-content">
    <a href="https://truyenngontinhhay.net/the-loai/ngon-tinh/">Ngôn Tình</a>
    <a href="https://truyenngontinhhay.net/the-loai/cuong-sung/">Cưỡng Sủng</a>
  </div>
  <div class="manga-excerpt">Một câu chuyện ngôn tình đầy nước mắt.</div>
</div>
</body></html>
''';
        final story = map.story(
          parser.story(html, fallbackId: 'la-phu-nhan-cua-han'),
        );

        expect(story.name, 'Là Phu Nhân Của Hắn');
        expect(story.author, 'Trúc Ngọc');
        expect(story.authorId, 'truc-ngoc');
        expect(story.genres, ['Ngôn Tình', 'Cưỡng Sủng']);
        // 'Completed' -> chuẩn hoá sang app.
        expect(story.statusName, 'Hoàn thành');
        expect(
          story.poster.url,
          'https://truyenngontinhhay.net/wp-content/uploads/cover.jpg',
        );
      },
    );

    test('trang lạ (soft 404) -> rỗng, không ném', () {
      const html = '<html><body><p>Trống.</p></body></html>';
      expect(map.story(parser.story(html, fallbackId: 'x')).name, isEmpty);
    });
  });

  group('chapters (AJAX)', () {
    test('bóc id `{storyId}/chuong-N[-slug]` và sắp xếp tăng dần', () {
      const html = '''
<ul class="main version-chap no-volumn">
  <li class="wp-manga-chapter"><a href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/chuong-2-duyen-phan/">Chương 2: Duyên phận</a></li>
  <li class="wp-manga-chapter"><a href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/chuong-1-khoi-dau/">Chương 1: Khởi đầu</a></li>
</ul>
''';
      final chaps = map.chapters(
        parser.chapters(html, storyId: 'la-phu-nhan-cua-han'),
      );
      expect(chaps.first.id, 'la-phu-nhan-cua-han/chuong-1-khoi-dau');
      expect(chaps.first.index, 1);
      expect(chaps.last.id, 'la-phu-nhan-cua-han/chuong-2-duyen-phan');
    });
  });

  group('chapterContent', () {
    test('bóc .reading-content và nối chương trước/sau', () {
      const html = '''
<html><head><title>Chương 1: Khởi đầu | Là Phu Nhân Của Hắn - Truyện Ngôn Tình Hay</title></head>
<body>
<div class="text-center">
  <a class="next_page" href="https://truyenngontinhhay.net/truyen/la-phu-nhan-cua-han/chuong-2-duyen-phan/">Sau</a>
</div>
<div class="reading-content">
  <div class="text-left">
    <p>Cô ngồi bên cửa sổ nhìn mưa rơi.</p>
  </div>
</div>
<div id="text-chapter-toolbar"></div>
</body></html>
''';
      final raw = parser.chapterContent(html, storyId: 'la-phu-nhan-cua-han')
        ..['id'] = 'la-phu-nhan-cua-han/chuong-1-khoi-dau';
      final cc = map.chapterContent(
        raw,
        fallbackId: 'la-phu-nhan-cua-han/chuong-1-khoi-dau',
      );

      expect(cc.bookId, 'la-phu-nhan-cua-han');
      expect(cc.name, 'Chương 1: Khởi đầu');
      expect(cc.paragraphs, ['Cô ngồi bên cửa sổ nhìn mưa rơi.']);
      expect(cc.prevId, isNull);
      expect(cc.nextId, 'la-phu-nhan-cua-han/chuong-2-duyen-phan');
      expect(cc.isLocked, isFalse);
    });
  });

  group('categories (thể loại)', () {
    test('bóc thể loại từ đường /the-loai/', () {
      const html = '''
<div class="manga-genres-list">
  <a href="https://truyenngontinhhay.net/the-loai/ngon-tinh/">Ngôn Tình</a>
</div>
''';
      final cats = map.categories(parser.categories(html));
      expect(cats.single.id, 'ngon-tinh');
      expect(cats.single.name, 'Ngôn Tình');
    });
  });
}
