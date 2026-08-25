import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_mapper.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_parser.dart';

/// Fixture cắt từ `truyendoc.vn` `2026-08-17`. WordPress đổi theme là mấy ca
/// này đỏ trước.
void main() {
  const parser = TruyenDocParser();
  const map = TruyenDocMapper();

  const home = '''
<section class="truyen-hot"><h2>Truyện hot</h2>
<ul class="book-list">
  <li><a href="https://truyendoc.vn/truyen/ba-y-thien-ha/">
    <img src="https://truyendoc.vn/wp-content/uploads/2021/12/ba-y-thien-ha.jpg" alt="Bá Y Thiên Hạ">
    <span class="book-name">Bá Y Thiên Hạ</span></a></li>
  <li><a href="https://truyendoc.vn/truyen/kiem-dong-cuu-thien/">
    <img src="https://truyendoc.vn/wp-content/uploads/2021/12/kiem-dong.jpg" alt="Kiếm Động Cửu Thiên">
    <span class="book-name">Kiếm Động Cửu Thiên</span></a></li>
</ul></section>
''';

  test('homeStories: bóc mục từ homepage', () {
    final stories = map.stories(parser.homeStories(home));
    expect(stories, hasLength(2));
    final s = stories.first;
    expect(s.id, 'ba-y-thien-ha');
    expect(s.name, 'Bá Y Thiên Hạ');
    expect(
      s.poster.url,
      'https://truyendoc.vn/wp-content/uploads/2021/12/ba-y-thien-ha.jpg',
    );
  });

  const detail = '''
<h1 class="book-title">THÔNG TIN TRUYỆN</h1>
<div class="book-info">
  <div class="book-info-left">
    <div class="book-thumb"><img src="https://truyendoc.vn/wp-content/uploads/2021/12/ba-y-thien-ha.jpg" alt="Bá Y Thiên Hạ"></div>
    <div><strong>Tác giả:</strong> <a href="https://truyendoc.vn/tac-gia/doc-co-lanh-gia">Độc Cô Lãnh Giả</a></div>
    <div><strong>Thể loại:</strong> <a href="https://truyendoc.vn/the-loai/di-gioi/">Dị Giới</a>, <a href="https://truyendoc.vn/the-loai/huyen-huyen/">Huyền Huyễn</a></div>
    <div><strong>Trạng thái:</strong> Đầy đủ</div>
    <div><strong>Nguồn:</strong> Sưu tầm</div>
  </div>
  <div class="book-info-right">
    <div class="book-name">Bá Y Thiên Hạ</div>
    <div><b>Bộ truyện Bá Y Thiên Hạ viết theo phong cách huyền huyễn. Đoạn Vân bị đưa đến thế giới khác.</b> Tiếp tục truyện.</div>
  </div>
</div>
<h2 class="book-title">DANH SÁCH CHƯƠNG</h2>
<ul class="chapter-list">
  <li><a href="https://truyendoc.vn/xem/ba-y-thien-ha/chuong-1-bao-vu-cuong-bon-chieu-loi-phach/" rel="bookmark" title="Chương 1: Bạo Vũ">Chương 1: Bạo Vũ</a></li>
  <li><a href="https://truyendoc.vn/xem/ba-y-thien-ha/chuong-2-luong-gioi-tuong-cach/" rel="bookmark" title="Chương 2: Lưỡng giới">Chương 2: Lưỡng giới</a></li>
</ul>
''';

  test('story detail: bóc tên/tác giả/genre/status/synopsis', () {
    final s = map.story(parser.story(detail, fallbackId: 'ba-y-thien-ha'));
    expect(s.id, 'ba-y-thien-ha');
    expect(s.name, 'Bá Y Thiên Hạ');
    expect(s.author, 'Độc Cô Lãnh Giả');
    // Trang tác giả JS-loaded nên không map authorId (UI ẩn dải "cùng tác giả").
    expect(s.authorId, '');
    expect(s.genres, ['di-gioi', 'huyen-huyen']);
    expect(s.statusName, 'Đầy đủ');
    expect(s.latestIndex, 2);
    expect(
      s.synopsis,
      'Bộ truyện Bá Y Thiên Hạ viết theo phong cách huyền huyễn. Đoạn Vân bị đưa đến thế giới khác.',
    );
  });

  test('chapters: id `{slug}/{chapterSlug}`, index từ chuong-N', () {
    final chaps = map.chapters(
      parser.chapters(detail, storyId: 'ba-y-thien-ha'),
    );
    expect(chaps, hasLength(2));
    expect(
      chaps.first.id,
      'ba-y-thien-ha/chuong-1-bao-vu-cuong-bon-chieu-loi-phach',
    );
    expect(chaps.first.index, 1);
    expect(chaps.first.name, 'Chương 1: Bạo Vũ');
  });

  const chapterPage = '''
<title>Chương 1: Bạo Vũ - TRUYỆN ĐỌC</title>
<div class="previous-post-link"></div>
<div class="next-post-link"><a href="https://truyendoc.vn/xem/ba-y-thien-ha/chuong-2-luong-gioi-tuong-cach/" rel="next">Chương tiếp &gt;</a></div>
<div class="post__detail"><h1 class="book-title">Chương 1: Bạo Vũ Cuồng Bôn</h1><div class="post__detail__cnt">
  <p>&#8211; Tại sao? Đoạn Vân thật sự không hiểu.</p>
  <p>&#8211; Không tại sao cả &#8211; Nữ hữu Kỳ Kỳ kiên quyết.</p>
</div></div>
''';

  test('chapterContent: bóc đoạn văn (giải mã entity) + next', () {
    final cc = map.chapterContent(
      parser.chapterContent(chapterPage, storyId: 'ba-y-thien-ha')
        ..['id'] = 'ba-y-thien-ha/chuong-1-bao-vu',
      fallbackId: 'ba-y-thien-ha/chuong-1-bao-vu',
    );
    expect(cc.name, 'Chương 1: Bạo Vũ Cuồng Bôn');
    expect(cc.paragraphs, [
      '– Tại sao? Đoạn Vân thật sự không hiểu.',
      '– Không tại sao cả – Nữ hữu Kỳ Kỳ kiên quyết.',
    ]);
    expect(cc.nextId, 'ba-y-thien-ha/chuong-2-luong-gioi-tuong-cach');
    expect(cc.prevId, isNull);
  });
}
