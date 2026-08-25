import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/madara/madara_mapper.dart';
import 'package:metruyen_moi/services/sources/madara/madara_parser.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Nguồn WordPress theme Madara — dùng chung `MadaraParser` + `MadaraMapper`
/// nhưng theo cấu hình riêng của `truyenchu.net` (prefix `/truyen/`, genre
/// `/the-loai/`, tác giả `/tac-gia/`, không cần `post_type` khi tìm kiếm).
/// Fixture dưới là HTML thật cắt từ theme wp-manga, chỉ lược bớt trường thừa —
/// site đổi cấu trúc là mấy ca này đỏ trước.
void main() {
  const parser = MadaraParser();
  final map = MadaraMapper(baseUrl: kTruyenChuNetSite.baseUrl);

  group('stories (home / genre / search)', () {
    test('bóc từng mục truyện — id/slug là slug, gắn bìa theo slug', () {
      const html = '''
<div class="page-item-detail">
  <div class="item-thumb">
    <a href="https://truyenchu.net/truyen/dao-hai-tu-tien/">
      <img src="https://truyenchu.net/wp-content/uploads/a.jpg">
    </a>
  </div>
  <div class="item-summary">
    <div class="post-title">
      <h3 class="h5"><a href="https://truyenchu.net/truyen/dao-hai-tu-tien/">Đạo Hải Tự Tiên</a></h3>
    </div>
  </div>
</div>
<div class="page-item-detail">
  <div class="post-title">
    <h3 class="h5"><a href="https://truyenchu.net/truyen/thuong-cung/">Thương Cung</a></h3>
  </div>
</div>
''';
      final stories = parser.stories(html);
      expect(stories, hasLength(2));

      final first = map.story(stories.first);
      expect(first.id, 'dao-hai-tu-tien');
      expect(first.slug, 'dao-hai-tu-tien');
      expect(first.name, 'Đạo Hải Tự Tiên');
      expect(
        first.poster.url,
        'https://truyenchu.net/wp-content/uploads/a.jpg',
      );

      // Item không ảnh -> rơi về tấm ảnh đầu tiên (không ném).
      final second = map.story(stories[1]);
      expect(second.slug, 'thuong-cung');
      expect(
        second.poster.url,
        'https://truyenchu.net/wp-content/uploads/a.jpg',
      );
    });

    test('tìm kiếm không cần post_type (searchNeedsPostType=false)', () {
      expect(kTruyenChuNetSite.searchNeedsPostType, isFalse);
      expect(
        kTruyenChuNetSite.pathOf('dao-hai-tu-tien'),
        'truyen/dao-hai-tu-tien/',
      );
    });
  });

  group('story (chi tiết)', () {
    test('bóc tên, bìa, tác giả, thể loại, trạng thái, synopsis', () {
      const html = '''
<html><head><title>Đạo Hải Tự Tiên - Truyện Chữ Net</title></head>
<body>
<div class="profile-manga">
  <div class="post-title item-title"><h1>Đạo Hải Tự Tiên</h1></div>
  <div class="summary_image">
    <a href="https://truyenchu.net/truyen/dao-hai-tu-tien/">
      <img src="https://truyenchu.net/wp-content/uploads/cover.jpg">
    </a>
  </div>
  <div class="tab-summary">
    <div class="post-content_item">
      <div class="summary-heading"><h5>Status</h5></div>
      <div class="summary-content">OnGoing</div>
    </div>
    <div class="author-content">
      <a href="https://truyenchu.net/tac-gia/ngu-tao/" title="Ngụ Tạo">Ngụ Tạo</a>
    </div>
  </div>
  <div class="genres-content">
    <a href="https://truyenchu.net/the-loai/tien-hiep/">Tiên Hiệp</a>
    <a href="https://truyenchu.net/the-loai/huyen-huyen/">Huyền Huyễn</a>
  </div>
  <div class="manga-excerpt">Đây là tóm tắt truyện, kể về một kiếm tu.</div>
</div>
</body></html>
''';
      final raw = parser.story(html, fallbackId: 'dao-hai-tu-tien');
      final story = map.story(raw);

      expect(story.id, 'dao-hai-tu-tien');
      expect(story.slug, 'dao-hai-tu-tien');
      expect(story.name, 'Đạo Hải Tự Tiên');
      expect(story.author, 'Ngụ Tạo');
      expect(story.authorId, 'ngu-tao');
      expect(story.genres, ['Tiên Hiệp', 'Huyền Huyễn']);
      // Status chữ tiếng Anh -> chuẩn hoá sang app.
      expect(story.statusName, 'Đang ra');
      expect(story.synopsis, 'Đây là tóm tắt truyện, kể về một kiếm tu.');
      expect(
        story.poster.url,
        'https://truyenchu.net/wp-content/uploads/cover.jpg',
      );
    });

    test('trang lạ (soft 404) -> rỗng, không ném', () {
      const html = '<html><body><p>Không có gì ở đây.</p></body></html>';
      final raw = parser.story(html, fallbackId: 'mac-dinh');
      expect(raw['name'], '');
      expect(map.story(raw).name, isEmpty);
    });
  });

  group('chapters (AJAX)', () {
    test('bóc id `{storyId}/chuong-N`, giữ thứ tự tăng dần theo index', () {
      const html = '''
<ul class="main version-chap no-volumn">
  <li class="wp-manga-chapter"><a href="https://truyenchu.net/truyen/dao-hai-tu-tien/chuong-2-hoa/">Chương 2: Hoa</a></li>
  <li class="wp-manga-chapter"><a href="https://truyenchu.net/truyen/dao-hai-tu-tien/chuong-3-buoi-sang/">Chương 3: Buổi sáng</a></li>
  <li class="wp-manga-chapter"><a href="https://truyenchu.net/truyen/dao-hai-tu-tien/chuong-1-khoi-dau/">Chương 1: Khởi đầu</a></li>
</ul>
''';
      final chaps = map.chapters(
        parser.chapters(html, storyId: 'dao-hai-tu-tien'),
      );
      expect(chaps, hasLength(3));
      expect(chaps.first.id, 'dao-hai-tu-tien/chuong-1-khoi-dau');
      expect(chaps.first.index, 1);
      expect(chaps.first.name, 'Chương 1: Khởi đầu');
      expect(chaps.last.index, 3);
      // Hậu tố tiêu đề giữ trong path — runtime tra id ngược về URL nguyên vẹn.
      expect(chaps.last.id, 'dao-hai-tu-tien/chuong-3-buoi-sang');
    });
  });

  group('chapterContent', () {
    test('bóc đoạn văn trong .reading-content, nối chương trước/sau', () {
      const html = '''
<html><head><title>Chương 2: Hoa | Đạo Hải Tự Tiên - Truyện Chữ Net</title></head>
<body>
<div class="text-center">
  <a class="prev_page" href="https://truyenchu.net/truyen/dao-hai-tu-tien/chuong-1-khoi-dau/">Chương trước</a>
  <a class="next_page" href="https://truyenchu.net/truyen/dao-hai-tu-tien/chuong-3-buoi-sang/">Chương sau</a>
</div>
<div class="reading-content">
  <div class="text-left">
    <p>Đoạn văn một của chương.</p>
    <p>Đoạn văn hai, có <b>in đậm</b> bên trong.</p>
  </div>
</div>
<div id="text-chapter-toolbar"></div>
</body></html>
''';
      final raw = parser.chapterContent(html, storyId: 'dao-hai-tu-tien')
        ..['id'] = 'dao-hai-tu-tien/chuong-2-hoa';
      final cc = map.chapterContent(
        raw,
        fallbackId: 'dao-hai-tu-tien/chuong-2-hoa',
      );

      expect(cc.bookId, 'dao-hai-tu-tien');
      expect(cc.name, 'Chương 2: Hoa');
      expect(cc.paragraphs, [
        'Đoạn văn một của chương.',
        'Đoạn văn hai, có in đậm bên trong.',
      ]);
      expect(cc.prevId, 'dao-hai-tu-tien/chuong-1-khoi-dau');
      expect(cc.nextId, 'dao-hai-tu-tien/chuong-3-buoi-sang');
      expect(cc.isLocked, isFalse);
    });
  });

  group('categories (thể loại)', () {
    test('bóc thể loại từ đường /the-loai/', () {
      const html = '''
<div class="manga-genres-list">
  <a href="https://truyenchu.net/the-loai/tien-hiep/">Tiên Hiệp</a>
  <a href="https://truyenchu.net/the-loai/huyen-huyen/">Huyền Huyễn</a>
</div>
''';
      final cats = map.categories(parser.categories(html));
      expect(cats.first.id, 'tien-hiep');
      expect(cats.first.name, 'Tiên Hiệp');
      expect(cats.map((c) => c.name), ['Tiên Hiệp', 'Huyền Huyễn']);
    });
  });
}
