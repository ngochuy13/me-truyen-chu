import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/madara/madara_mapper.dart';
import 'package:metruyen_moi/services/sources/madara/madara_parser.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// Nguồn WordPress theme Madara `truyendichfree.com` — dùng chung
/// `MadaraParser` + `MadaraMapper` theo cấu hình riêng: prefix `/manga/`, genre
/// `/manga-genre/`, tác giả `/manga-author/`, **tìm kiếm phải thêm
/// `&post_type=wp-manga`** (khác truyenchu.net). Fixture là HTML thật cắt từ
/// theme wp-manga, lược bớt trường thừa — site đổi cấu trúc là các ca này đỏ.
void main() {
  const parser = MadaraParser();
  final map = MadaraMapper(baseUrl: kTruyenDichFreeSite.baseUrl);

  group('cấu hình site', () {
    test('prefix /manga/ và search cần post_type=wp-manga', () {
      expect(kTruyenDichFreeSite.slugPrefix, 'manga');
      expect(kTruyenDichFreeSite.genreBase, 'manga-genre');
      expect(kTruyenDichFreeSite.authorBase, 'manga-author');
      expect(kTruyenDichFreeSite.searchNeedsPostType, isTrue);
      expect(kTruyenDichFreeSite.pathOf('toi-ai-noi'), 'manga/toi-ai-noi/');
    });
  });

  group('stories (home / genre / search)', () {
    test('bóc từng mục — id/slug là slug (không có ảnh thì không ném)', () {
      const html = '''
<div class="page-item-detail">
  <div class="item-thumb">
    <a href="https://truyendichfree.com/manga/toi-ai-noi/">
      <img src="https://truyendichfree.com/wp-content/uploads/b.jpg">
    </a>
  </div>
  <div class="item-summary">
    <div class="post-title"><h3 class="h5"><a href="https://truyendichfree.com/manga/toi-ai-noi/">Tôi Ai Nói</a></h3></div>
  </div>
</div>
''';
      final story = map.story(parser.stories(html).single);
      expect(story.slug, 'toi-ai-noi');
      expect(story.name, 'Tôi Ai Nói');
      expect(
        story.poster.url,
        'https://truyendichfree.com/wp-content/uploads/b.jpg',
      );
    });
  });

  group('story (chi tiết)', () {
    test(
      'bóc tên, bìa, tác giả /manga-author/, thể loại /manga-genre/, trạng thái',
      () {
        const html = '''
<html><head><title>Tôi Ai Nói - Truyện Dịch Free</title></head>
<body>
<div class="profile-manga">
  <div class="post-title item-title"><h1>Tôi Ai Nói</h1></div>
  <div class="summary_image">
    <a href="https://truyendichfree.com/manga/toi-ai-noi/">
      <img src="https://truyendichfree.com/wp-content/uploads/cover.jpg">
    </a>
  </div>
  <div class="tab-summary">
    <div class="post-content_item">
      <div class="summary-heading"><h5>Tình trạng</h5></div>
      <div class="summary-content">Ongoing</div>
    </div>
    <div class="author-content">
      <a href="https://truyendichfree.com/manga-author/duong-hoa/" title="Dương Hoa">Dương Hoa</a>
    </div>
  </div>
  <div class="genres-content">
    <a href="https://truyendichfree.com/manga-genre/ngon-tinh/">Ngôn Tình</a>
  </div>
  <div class="manga-excerpt">Câu chuyện tình cảm hiện đại.</div>
</div>
</body></html>
''';
        final story = map.story(parser.story(html, fallbackId: 'toi-ai-noi'));

        expect(story.name, 'Tôi Ai Nói');
        expect(story.author, 'Dương Hoa');
        expect(story.authorId, 'duong-hoa');
        expect(story.genres, ['Ngôn Tình']);
        // 'Ongoing' -> chuẩn hoá sang app.
        expect(story.statusName, 'Đang ra');
        expect(story.synopsis, 'Câu chuyện tình cảm hiện đại.');
        expect(
          story.poster.url,
          'https://truyendichfree.com/wp-content/uploads/cover.jpg',
        );
      },
    );
  });

  group('chapters (AJAX)', () {
    test('bóc id `{storyId}/chuong-N` và sắp xếp tăng dần', () {
      const html = '''
<ul class="main version-chap no-volumn">
  <li class="wp-manga-chapter"><a href="https://truyendichfree.com/manga/toi-ai-noi/chuong-10-cai-ket/">Chương 10: Cái kết</a></li>
  <li class="wp-manga-chapter"><a href="https://truyendichfree.com/manga/toi-ai-noi/chuong-9-doi-dau/">Chương 9: Đối đầu</a></li>
</ul>
''';
      final chaps = map.chapters(parser.chapters(html, storyId: 'toi-ai-noi'));
      expect(chaps.first.id, 'toi-ai-noi/chuong-9-doi-dau');
      expect(chaps.first.index, 9);
      expect(chaps.last.id, 'toi-ai-noi/chuong-10-cai-ket');
    });
  });

  group('chapterContent', () {
    test('bóc .reading-content và nối chương trước/sau', () {
      const html = '''
<html><head><title>Chương 9: Đối đầu | Tôi Ai Nói - Truyện Dịch Free</title></head>
<body>
<div class="text-center">
  <a class="prev_page" href="https://truyendichfree.com/manga/toi-ai-noi/chuong-8-gap-go/">Trước</a>
  <a class="next_page" href="https://truyendichfree.com/manga/toi-ai-noi/chuong-10-cai-ket/">Sau</a>
</div>
<div class="reading-content">
  <div class="text-left">
    <p>Lần đầu gặp nhau ở quán cà phê góc phố.</p>
    <p>Hai người nhìn nhau không nói.</p>
  </div>
</div>
<div id="text-chapter-toolbar"></div>
</body></html>
''';
      final raw = parser.chapterContent(html, storyId: 'toi-ai-noi')
        ..['id'] = 'toi-ai-noi/chuong-9-doi-dau';
      final cc = map.chapterContent(
        raw,
        fallbackId: 'toi-ai-noi/chuong-9-doi-dau',
      );

      expect(cc.bookId, 'toi-ai-noi');
      expect(cc.name, 'Chương 9: Đối đầu');
      expect(cc.paragraphs, [
        'Lần đầu gặp nhau ở quán cà phê góc phố.',
        'Hai người nhìn nhau không nói.',
      ]);
      expect(cc.prevId, 'toi-ai-noi/chuong-8-gap-go');
      expect(cc.nextId, 'toi-ai-noi/chuong-10-cai-ket');
    });
  });

  group('categories (thể loại)', () {
    test('bóc thể loại từ đường /manga-genre/', () {
      const html = '''
<div class="manga-genres-list">
  <a href="https://truyendichfree.com/manga-genre/ngon-tinh/">Ngôn Tình</a>
  <a href="https://truyendichfree.com/manga-genre/hien-dai/">Hiện Đại</a>
</div>
''';
      final cats = map.categories(parser.categories(html));
      expect(cats.first.id, 'ngon-tinh');
      expect(cats.map((c) => c.name), ['Ngôn Tình', 'Hiện Đại']);
    });
  });
}
