import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_parser.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_site.dart';

/// Hai nguồn này **cào HTML**, không có API — nên test bám vào đúng khuôn thẻ
/// thật (cắt từ trang thật `2026-08-10`). Site đổi giao diện là mấy ca này đỏ
/// trước khi người dùng thấy trang trắng.
///
/// Phần lớn ca chạy trên khuôn `truyenhoan.com`; cuối file có ca riêng cho
/// `truyenfull.live` — cùng engine nhưng URL truyện/chương khác kiểu.
void main() {
  final parser = TruyenFullParser(kTruyenHoanSite);

  const listBlock = '''
<div class="row" itemscope itemtype="https://schema.org/Book">
  <div class="col-xs-3 col-list-image"><div><div
    data-image="https://cdn.truyenhoan.com/medias/covers/19/19329-tu-tien_cover_small.jpg"
    data-desk-image="https://cdn.truyenhoan.com/medias/covers/19/19329-tu-tien_cover_list.jpg"
    data-classname="cover" class="lazyimg"></div></div></div>
  <div class="col-xs-9 col-list-info"><div>
    <h3 class="truyen-title" itemprop="name"><a href="https://truyenhoan.com/tu-tien.19329/"
      title="Tu Tiên" itemprop="url">Tu Ti&#234;n</a></h3>
    <span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span> Đại Thừa Tôn Giả</span>
    <span class="author"><span class="glyphicon glyphicon-list"></span> 2.043 chương</span>
  </div></div>
</div>
<div class="row" itemscope itemtype="https://schema.org/Book">
  <div class="col-xs-9 col-list-info"><div>
    <h3 class="truyen-title" itemprop="name"><a href="https://truyenhoan.com/di-do-lu-xa.10217/"
      title="Dị Độ Lữ Xã" itemprop="url">Dị Độ Lữ Xã</a></h3>
    <span class="author" itemprop="author"><span class="glyphicon glyphicon-pencil"></span> Viễn Đồng</span>
    <span class="author"><span class="glyphicon glyphicon-list"></span> 779 chương</span>
  </div></div>
</div>''';

  test('danh sách: id = path truyện, tác giả không dính thẻ icon', () {
    final list = parser.stories(listBlock);

    expect(list, hasLength(2));
    expect(list.first['id'], 'tu-tien.19329');
    expect(list.first['slug'], 'tu-tien');
    expect(list.first['name'], 'Tu Tiên'); // đã giải thực thể HTML
    // Tên tác giả nằm sau một cặp <span> rỗng — bắt hụt là ra chuỗi trống.
    expect(list.first['author'], 'Đại Thừa Tôn Giả');
    expect(list.first['chapters'], 2043); // "2.043 chương"
    expect(list.first['cover'], endsWith('19329-tu-tien_cover_list.jpg'));
    expect(list.last['id'], 'di-do-lu-xa.10217');
  });

  const bookPage = '''
<h1 class="title" itemprop="name">Tu Tiên</h1>
<div class="books"><div class="book"><img
  src="https://cdn.truyenhoan.com/medias/covers/19/19329-tu-tien_cover_large.jpg"
  alt="Tu Tiên" itemprop="image"></div></div>
<div class="info">
  <div><h3>Tác giả:</h3><a itemprop="author" href="https://truyenhoan.com/tac-gia/dai-thua-ton-gia/"
    title="Đại Thừa Tôn Giả">Đại Thừa Tôn Giả</a></div>
  <div><h3>Thể loại:</h3><a href="https://truyenhoan.com/truyen-tien-hiep/hoan/" itemprop="genre"
    title="Tiên Hiệp">Tiên Hiệp</a></div>
  <div><h3>Trạng thái:</h3><span class="text-primary">Đang ra</span></div>
</div>
<div class="rate"><span itemprop="ratingValue">7.5</span></div>
<div class="desc-text desc-text-full"><p>Phàm nhân lưu, xấu bụng.</p><p>Trùng sinh tu tiên giới.</p></div>
<div class="col-truyen-side"><ul>
  <li><a href="https://truyenhoan.com/truyen-ngon-tinh/hoan/" itemprop="genre">Ngôn Tình</a></li>
</ul></div>
<div id="list-chapter"><ul class="list-chapter">
  <li><a href="https://truyenhoan.com/tu-tien/chuong-1.html"
    title="Tu Tiên - Chương 1:  Tiên duyên mở đầu">Chương 1</a></li>
  <li><a href="https://truyenhoan.com/tu-tien/chuong-2.html"
    title="Tu Tiên - Chương 2: Dược đường">Chương 2</a></li>
</ul></div>
<div class="col-truyen-side">
  <a href="https://truyenhoan.com/truyen-khac/chuong-99.html" title="Truyện khác - Chương 99">mới nhất</a>
</div>''';

  test('trang truyện: chỉ lấy thể loại của chính truyện', () {
    final s = parser.story(bookPage, id: 'tu-tien.19329');

    expect(s['name'], 'Tu Tiên');
    expect(s['author'], 'Đại Thừa Tôn Giả');
    expect(s['author_id'], 'dai-thua-ton-gia'); // slug trang /tac-gia/
    expect(s['status'], 'Đang ra');
    expect(s['rating'], 7.5);
    expect(s['synopsis'], 'Phàm nhân lưu, xấu bụng.\nTrùng sinh tu tiên giới.');
    // Sidebar cũng gắn itemprop="genre" -> quét cả trang là dính "Ngôn Tình".
    expect(s['genres'], ['Tiên Hiệp']);
  });

  test('URL lạ trả trang chủ (soft 404) -> rỗng, không ném lỗi', () {
    expect(parser.story('<html>trang chủ</html>', id: 'x.1'), isEmpty);
    expect(parser.stories('<html>trang chủ</html>'), isEmpty);
  });

  test('chương: chỉ trong #list-chapter, tên bỏ phần tên truyện', () {
    final chapters = parser.chapters(bookPage);

    expect(
      chapters,
      hasLength(2),
    ); // không dính "chương mới nhất" của truyện khác
    expect(chapters.first['id'], 'tu-tien/chuong-1');
    expect(chapters.first['index'], 1);
    expect(chapters.first['name'], 'Chương 1: Tiên duyên mở đầu');
  });

  const chapterPage = '''
<a id="next_chap" href="https://truyenhoan.com/tu-tien/chuong-2.html">Chương sau</a>
<a id="prev_chap" href="javascript:void(0)">Chương trước</a>
<h2><span class="chapter-text">Chương 1: </span>Tiên duyên mở đầu</h2>
<div id="chapter-c" class="chapter-c">Chương 1: Tiên duyên mở đầu&#13;
Thanh Sơn trấn, Bạch Nhân Đường&#13;
<div class="ads-holder"><script>quang_cao()</script>QUẢNG CÁO</div>
Nửa đêm, ráng chiều chiếu đầy nửa ngày.&#13;
</div>
<div class="chapter-nav"></div>''';

  test('nội dung: bỏ quảng cáo, bỏ dòng lặp tên chương, lấy next/prev', () {
    final c = parser.chapterContent(chapterPage, id: 'tu-tien/chuong-1');

    expect(c['index'], 1);
    expect(c['name'], 'Chương 1: Tiên duyên mở đầu');
    expect(c['paragraphs'], [
      'Thanh Sơn trấn, Bạch Nhân Đường',
      'Nửa đêm, ráng chiều chiếu đầy nửa ngày.',
    ]);
    expect(c['next_id'], 'tu-tien/chuong-2');
    expect(c['prev_id'], isNull); // href là javascript:void(0)
  });

  test('thể loại lấy từ menu trang chủ, không trùng lặp', () {
    const menu = '''
<li><a href="https://truyenhoan.com/truyen-tien-hiep/hoan/" title="Truyện Tiên Hiệp hoàn">Tiên Hiệp Hoàn</a></li>
<li><a href="https://truyenhoan.com/truyen-ngon-tinh/hoan/" title="Truyện Ngôn Tình hoàn">Ngôn Tình Hoàn</a></li>
<li><a href="https://truyenhoan.com/truyen-tien-hiep/hoan/" title="Truyện Tiên Hiệp hoàn">Tiên Hiệp Hoàn</a></li>''';

    final cats = parser.categories(menu);

    expect(cats, hasLength(2));
    expect(cats.first, {'id': 'truyen-tien-hiep', 'name': 'Tiên Hiệp'});
  });

  // --------------------------------------------------------------------------
  // truyenfull.live: cùng engine, khác đường dẫn truyện/chương/thể loại.
  // --------------------------------------------------------------------------

  group('truyenfull.live', () {
    final live = TruyenFullParser(kTruyenFullSite);

    test('id truyện không có phần số, tên nằm trong <h1><a>', () {
      const page = '''
<div class="row" itemscope itemtype="https://schema.org/Book">
  <h3 class="truyen-title" itemprop="name"><a href="https://truyenfull.live/bao-to-giua-doi-thuong/"
    itemprop="url">Bão Tố Giữa Đời Thường</a></h3>
  <span class="author" itemprop="author"><span class="glyphicon"></span> Mạn Mạn</span>
  <span class="author"><span class="glyphicon"></span> 120 chương</span>
</div>''';

      final list = live.stories(page);

      expect(list.single['id'], 'bao-to-giua-doi-thuong');
      expect(list.single['slug'], 'bao-to-giua-doi-thuong');
      expect(list.single['author'], 'Mạn Mạn');
      expect(list.single['chapters'], 120);
    });

    test('trang truyện: h1 bọc thẻ a, không có điểm đánh giá', () {
      const page = '''
<h1><a href="https://truyenfull.live/bao-to-giua-doi-thuong/">Bão Tố Giữa Đời Thường</a></h1>
<div class="info">
  <div><h3>Tác giả:</h3><a itemprop="author" href="https://truyenfull.live/tac-gia/man-man/">Mạn Mạn</a></div>
  <div><h3>Thể loại:</h3><a href="https://truyenfull.live/the-loai/tien-hiep/" itemprop="genre">Tiên Hiệp</a></div>
  <div><h3>Trạng thái:</h3><span class="text-success">Full</span></div>
</div>
<div class="desc-text"><p>Giới thiệu.</p></div>''';

      final s = live.story(page, id: 'bao-to-giua-doi-thuong');

      expect(s['name'], 'Bão Tố Giữa Đời Thường');
      expect(s['author_id'], 'man-man');
      expect(s['status'], 'Full');
      expect(s['genres'], ['Tiên Hiệp']);
      expect(s['rating'], 0); // site bỏ khối đánh giá
    });

    test('URL chương kết thúc bằng "/" chứ không phải ".html"', () {
      const page = '''
<div id="list-chapter"><ul class="list-chapter">
  <li><a href="https://truyenfull.live/bao-to-giua-doi-thuong/chuong-1/"
    title="Bão Tố Giữa Đời Thường - Chương 1: Khởi đầu">Chương 1</a></li>
</ul></div>''';

      expect(
        live.chapters(page).single['id'],
        'bao-to-giua-doi-thuong/chuong-1',
      );
      // Khuôn của site kia (.html) không được lọt sang.
      expect(parser.chapters(page), isEmpty);
    });

    test('không ghi "N chương" -> lấy số chương mới nhất từ link', () {
      const page = '''
<div class="row" itemscope itemtype="https://schema.org/Book">
  <h3 class="truyen-title" itemprop="name"><a href="https://truyenfull.live/bao-to/">Bão Tố</a></h3>
  <div class="col-xs-2 text-info"><a href="https://truyenfull.live/bao-to/chuong-20/"
    title="Bão Tố - Chương 20"><span class="chapter-text">Chương </span>20</a></div>
</div>''';

      final s = live.stories(page).single;

      expect(s['chapters'], 0); // mục không ghi tổng
      expect(s['latest'], 20); // nhưng có link chương mới nhất
    });

    test('"N chương" trong menu lọc KHÔNG được tính là tổng số chương', () {
      // Sidebar site này có menu "Dưới 100 chương", "100 - 500 chương"…
      const page = '''
<meta name="description" content="Đọc truyện Thần Đạo Đan Tôn, đã full mới nhất tại Truyenfull">
<h1><a href="https://truyenfull.live/than-dao/">Thần Đạo</a></h1>
<div class="info"><div><h3>Trạng thái:</h3><span>Full</span></div></div>
<div class="col-truyen-side"><ul>
  <li><a href="https://truyenfull.live/top-truyen/duoi-100-chuong/" title="Dưới 100 chương">Dưới 100 chương</a></li>
  <li><a href="https://truyenfull.live/top-truyen/100-500-chuong/" title="100 - 500 chương">100 - 500 chương</a></li>
</ul></div>''';

      // Tin nhầm menu là "100 chương" -> danh sách chương dừng ở chương 100.
      expect(live.story(page, id: 'than-dao')['chapters'], 0);
    });

    test('thể loại đọc từ /the-loai/, bỏ trang danh sách trùng khuôn', () {
      const menu = '''
<a href="https://truyenfull.live/the-loai/tien-hiep/" title="Truyện Tiên Hiệp">Tiên Hiệp</a>
<a href="https://truyenfull.live/the-loai/ngon-tinh/" title="Truyện Ngôn Tình">Ngôn Tình</a>''';

      final cats = live.categories(menu);

      expect(cats, hasLength(2));
      expect(cats.first, {'id': 'tien-hiep', 'name': 'Tiên Hiệp'});
    });
  });
}
