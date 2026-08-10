import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyenhoan/truyenhoan_parser.dart';

/// Nguồn này **cào HTML**, không có API — nên test bám vào đúng khuôn thẻ thật
/// của `truyenhoan.com` (cắt từ trang thật `2026-08-10`). Site đổi giao diện là
/// mấy ca này đỏ trước khi người dùng thấy trang trắng.
void main() {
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
    final list = TruyenHoanParser.stories(listBlock);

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
    final s = TruyenHoanParser.story(bookPage, id: 'tu-tien.19329');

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
    expect(TruyenHoanParser.story('<html>trang chủ</html>', id: 'x.1'), isEmpty);
    expect(TruyenHoanParser.stories('<html>trang chủ</html>'), isEmpty);
  });

  test('chương: chỉ trong #list-chapter, tên bỏ phần tên truyện', () {
    final chapters = TruyenHoanParser.chapters(bookPage);

    expect(chapters, hasLength(2)); // không dính "chương mới nhất" của truyện khác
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
    final c = TruyenHoanParser.chapterContent(chapterPage, id: 'tu-tien/chuong-1');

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

    final cats = TruyenHoanParser.categories(menu);

    expect(cats, hasLength(2));
    expect(cats.first, {'id': 'truyen-tien-hiep', 'name': 'Tiên Hiệp'});
  });
}
