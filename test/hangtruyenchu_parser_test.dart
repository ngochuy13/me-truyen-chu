import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/hangtruyenchu/hangtruyenchu_mapper.dart';
import 'package:metruyen_moi/services/sources/hangtruyenchu/hangtruyenchu_parser.dart';
import 'package:metruyen_moi/services/sources/hangtruyenchu/hangtruyenchu_site.dart';

/// Fixture cắt từ `hangtruyenchu.com` `2026-08-17`. Site đổi giao diện là mấy
/// ca này đỏ trước.
void main() {
  const parser = HangTruyenChuParser();
  final map = HangTruyenChuMapper(baseUrl: kHangTruyenChuSite.baseUrl);

  const storyItem = '''
<div id="story-list-container">
<div class="story-item">
  <a href="/truyen/2277" class="story-poster-container"><img src="/stories/2277.jpg" class="story-poster" alt="Cửu Tinh Bá Thể Quyết"></a>
  <div class="story-content">
    <a href="/truyen/2277" class="story-title mb-1 d-inline-block"><span class="badge">Convert</span> Cửu Tinh Bá Thể Quyết</a>
    <div class="story-meta">
      <span><i class="fas fa-user-edit"></i> Bình Phàm Ma Thuật Sư</span>
      <span><i class="fas fa-tag"></i> Huyền Huyễn</span>
      <span><i class="fa-solid fa-list-ol"></i> 7288 chương</span>
      <span class="text-success"><i class="fas fa-spinner"></i> Đang ra</span>
    </div>
    <div class="story-desc mb-2">Là Đan Đế trọng sinh? Long Trần tu hành công pháp.</div>
  </div>
</div>
</div>
''';

  test('stories: bóc mục danh sách', () {
    final stories = map.stories(parser.stories(storyItem));
    expect(stories, hasLength(1));
    final s = stories.first;
    expect(s.id, '2277');
    expect(s.name, 'Cửu Tinh Bá Thể Quyết');
    expect(s.author, 'Bình Phàm Ma Thuật Sư');
    expect(s.genres, ['Huyền Huyễn']);
    expect(s.chapterCount, 7288);
    expect(s.latestIndex, 7288);
    expect(s.statusName, 'Đang ra');
    expect(s.synopsis, 'Là Đan Đế trọng sinh? Long Trần tu hành công pháp.');
    expect(s.poster.url, 'https://hangtruyenchu.com/stories/2277.jpg');
  });

  const detail = '''
<div class="story-header mb-4">
  <img src="/stories/1992.jpg" class="story-poster" alt="Bắt Đầu Trở Thành Thủ Tọa">
  <h2 class="fw-bold mb-2"><span class="badge">Convert</span><span class="align-middle">Bắt Đầu Trở Thành Thủ Tọa, Đánh Dấu Cực Đạo Đế Binh!</span></h2>
  <div class="mb-3"><a href="/tac-gia/Sách Đản Chuyên Gia" class="tag-pill"><i class="fa-solid fa-user-pen"></i> Sách Đản Chuyên Gia</a><span class="tag-pill text-success">Đang ra</span><a href="/danh-sach?cat=huyen-huyen" class="tag-pill">Huyền Huyễn</a></div>
  <div><div class="stat-val">1552</div><div class="stat-label">Lượt xem</div><div class="stat-val">1</div><div class="stat-label">Theo dõi</div></div>
</div>
<script>document.querySelectorAll('[data-share]').forEach(btn => {});</script>
<div class="tab-pane fade show active" id="tab-info">
  <div class="content-text" style="line-height: 1.8; color: #333;">
    Bởi vì chết qua một lần, Hoa Vân Phi đánh dấu 100 năm.<br><br>	&quot;Ta vô địch!&quot;
  </div>
  <hr class="my-4">
  <span class="text-muted me-3">Người đăng:</span> <a href="/nguoi-dang/huu-duyen" class="tag-pill">Hữu Duyên</a>
  <span class="text-muted me-3">Chương mới:</span>
</div>
<div id="chapter-list-container"><div class="col-md-6 col-12"><a href="/doc-truyen/1992/chuong/1" class="chapter-item-link text-truncate" data-chap-num="1">Chương 1: Bắt đầu đánh dấu</a></div><div class="col-md-6 col-12"><a href="/doc-truyen/1992/chuong/2" class="chapter-item-link text-truncate" data-chap-num="2">Chương 2: Tới</a></div></div>
''';

  test('story detail: synopsis lấy từ .content-text, không nuốt HTML', () {
    final synopsis = map
        .story(parser.story(detail, fallbackId: '1992'))
        .synopsis;
    expect(synopsis, isNot(contains('<')));
    expect(synopsis, isNot(contains('forEach')));
  });

  test('story detail: bóc tiêu đề/tác giả/thể loại/status/stats/synopsis', () {
    final s = map.story(parser.story(detail, fallbackId: '1992'));
    expect(s.id, '1992');
    expect(s.name, 'Bắt Đầu Trở Thành Thủ Tọa, Đánh Dấu Cực Đạo Đế Binh!');
    expect(s.author, 'Sách Đản Chuyên Gia');
    expect(s.genres, ['Huyền Huyễn']);
    expect(s.statusName, 'Đang ra');
    expect(s.viewCount, 1552);
    expect(s.bookmarkCount, 1);
    expect(s.latestIndex, 2);
    expect(
      s.synopsis,
      'Bởi vì chết qua một lần, Hoa Vân Phi đánh dấu 100 năm.\n"Ta vô địch!"',
    );
  });

  test('chapters: id `{id}/{n}`, index từ href', () {
    final chaps = map.chapters(parser.chapters(detail, storyId: '1992'));
    expect(chaps, hasLength(2));
    expect(chaps.first.id, '1992/1');
    expect(chaps.first.index, 1);
    expect(chaps.first.name, 'Chương 1: Bắt đầu đánh dấu');
  });

  const chapterPage = '''
<title>Chương 1: Bắt đầu đánh dấu - Bắt Đầu Trở Thành Thủ Tọa</title>
<a href="/doc-truyen/1992/chuong/1" class="chapter-nav-btn btn-prev-chap">Chương Trước</a>
<a href="/doc-truyen/1992/chuong/3" class="chapter-nav-btn btn-next-chap">Chương Sau</a>
<select><option value="/doc-truyen/1992/chuong/2" selected>Chương 2</option></select>
<div class="chapter-content p-4"><p>Đoạn một.</p><p>Đoạn hai.</p></div>
''';

  test('chapterContent: bóc đoạn văn + prev/next', () {
    final cc = map.chapterContent(
      parser.chapterContent(chapterPage, storyId: '1992')..['id'] = '1992/2',
      fallbackId: '1992/2',
    );
    expect(cc.name, 'Chương 1: Bắt đầu đánh dấu');
    expect(cc.index, 2);
    expect(cc.paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    expect(cc.prevId, '1992/1');
    expect(cc.nextId, '1992/3');
  });

  test('categories: bóc menu thể loại dropdown', () {
    const home = '''
<a class="dropdown-item" href="/danh-sach?cat=hien-dai"><i class="fa-solid"></i> Hiện Đại</a>
<a class="dropdown-item" href="/danh-sach?cat=tien-hiep"><i class="fa-solid"></i> Tiên Hiệp</a>
''';
    final cats = map.categories(parser.categories(home));
    expect(cats, hasLength(2));
    expect(cats.first.id, 'hien-dai');
    expect(cats.first.name, 'Hiện Đại');
  });
}
