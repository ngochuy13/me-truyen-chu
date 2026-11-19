import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyentv/truyentv_parser.dart';
import 'package:metruyen_moi/services/sources/truyentv/truyentv_site.dart';

/// Nguồn **cào HTML**, không có API đọc — test bám vào đúng khuôn thẻ thật
/// (cắt từ `tvtruyen.vip` `2026-08-17`), chỉ cắt gọn bớt thuộc tính trình bày.
/// Site đổi giao diện là mấy ca này đỏ trước khi người dùng thấy trang trắng.
void main() {
  final parser = TruyenTvParser(kTruyenTvSite);

  const listOne = '''
<div class="info-mobile-card">
    <div class="info-image">
        <img src="https://cdn-2.cscldsck.com/comics/thumb/cong-chua-that-sung-nam-lai-menh.webp"
            alt="Hình ảnh truyện CÔNG CHÚA THẤT SỦNG NẮM LẠI MỆNH" />
    </div>
    <div class="detail">
        <div class="name">
                <a href="https://www.tvtruyen1.com/cong-chua-that-sung-nam-lai-menh.html"
                    title="CÔNG CHÚA THẤT SỦNG NẮM LẠI MỆNH">CÔNG CHÚA</a>
                <span class="label-title label-full"></span>
            </div>
            <div class="view-count-inline"><svg></svg> 0 </div>
        <div class="info-latest-chapter">
            <a href="https://www.tvtruyen1.com/cong-chua-that-sung-nam-lai-menh/chuong-5"
                title="CÔNG CHÚA - Chương 5"><div class="chapter-text">Chương 5</div></a>
        </div>
    </div>
</div>
''';

  const listTwo = '''
<div class="info-mobile-card">
    <div class="info-image">
        <img src="https://cdn-2.cscldsck.com/comics/thumb/den-sang-nguoi-ben-canh.webp" />
    </div>
    <div class="detail">
        <div class="name">
            <a href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh.html"
                title="Đèn Sáng Người Bên Cạnh">Đèn Sáng Người Bên Cạnh</a>
        </div>
        <div class="info-latest-chapter">
            <a href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh/chuong-5"
                title="Đèn - Chương 5">Chương 5</a>
        </div>
    </div>
</div>
''';

  test(
    'danh sách: id = slug, tên giải thực thể, số chương = chương lớn nhất',
    () {
      final list = parser.stories('$listOne$listTwo');

      expect(list, hasLength(2));
      expect(list.first['id'], 'cong-chua-that-sung-nam-lai-menh');
      expect(list.first['name'], 'CÔNG CHÚA THẤT SỦNG NẮM LẠI MỆNH');
      expect(list.first['latest'], 5);
      expect(list.first['status'], 'Full'); // có label-full
      expect(list.first['cover'], startsWith('https://'));

      // Card thứ hai không có label full -> status rỗng, nhưng vẫn đủ id.
      expect(list.last['id'], 'den-sang-nguoi-ben-canh');
      expect(list.last['status'], '');
    },
  );

  test('trang lạ / không có card -> rỗng, không ném lỗi', () {
    expect(parser.stories('<html><body>trang chủ</body></html>'), isEmpty);
    expect(parser.stories(''), isEmpty);
  });

  const bookPage = '''
<script type="application/ld+json">
{"@type":"Book","name":"Đèn Sáng Người Bên Cạnh",
 "description": "Ngày đầu tiên chuyển đến nhà mới, người hàng xóm bên cạnh đã tìm tới cửa.\\nBên cạnh lập tức vang lên tiếng hét.",
 "genre": ["Hiện đại"]}
</script>
<h3 class="title" itemprop="name" id="comic_name" data-comic_slug="den-sang-nguoi-ben-canh">Đèn Sáng Người Bên Cạnh</h3>
<div class="book"><img itemprop="image" src="https://cdn-2.cscldsck.com/comics/thumb/den-sang-nguoi-ben-canh.webp" /></div>
<div class="genres">
  <a class="item-value" itemprop="genre" href="https://www.tvtruyen1.com/the-loai/hien-dai.html" title="Hiện đại">Hiện đại</a>
</div>
<div class="author">
  <a class="item-value" itemprop="author" href="https://www.tvtruyen1.com/tac-gia" title=""></a>
</div>
<div><h3>Trạng thái:</h3><span class="text-success item-value">Full</span></div>
<div><h3>Lượt xem:</h3><span>1.234</span></div>
<div><h3>Chương mới nhất:</h3>
  <a href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh/chuong-5">Chương 5</a>
</div>
''';

  test('trang chi tiết: name, cover, thể loại, tác giả, trạng thái, mô tả', () {
    final s = parser.story(bookPage, id: 'den-sang-nguoi-ben-canh');

    expect(s['name'], 'Đèn Sáng Người Bên Cạnh');
    expect(
      s['cover'],
      'https://cdn-2.cscldsck.com/comics/thumb/den-sang-nguoi-ben-canh.webp',
    );
    expect(s['genres'], ['Hiện đại']);
    expect(s['author'], ''); // tác giả trống -> không tạo dải "cùng tác giả"
    expect(s['status'], 'Full');
    expect(s['views'], 1234);
    expect(s['latest'], 5);
    // Mô tả chỉ có trong khối JSON-LD, kèm ký tự \n trong chuỗi JSON.
    expect(s['synopsis'], contains('Ngày đầu tiên chuyển đến nhà mới'));
    expect(s['synopsis'], isNot(contains(r'\n')));
  });

  test('trang chi tiết thiếu tên -> rỗng (soft 404)', () {
    expect(
      parser.story('<html><body>trang chủ</body></html>', id: 'x'),
      isNot(containsPair('name', isNotEmpty)),
    );
  });

  const chapterPage = '''
<h2><a class="chapter-title" href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh/chuong-5"
    title="Đèn Sáng Người Bên Cạnh - Chương 5">
    <span class="chapter-text-info"><span>#5. Chương 5</span></a></h2>
<div id="chapter-content">
  <div>
    <p>Đoạn thứ nhất.</p>
    <p>Đoạn thứ hai, văn bản <b>viết hoa</b>.</p>
  </div>
</div>
<div class="clear"></div>
<div class="chapter-modal-pagination">
  <a class="chapter-modal-prev " href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh/chuong-4">Chương 4</a>
  <a class="chapter-modal-next disabled" href="https://www.tvtruyen1.com/den-sang-nguoi-ben-canh">Hết chương</a>
</div>
''';

  test('chương: tên sạch, đoạn văn, prev/next (next hết chương -> null)', () {
    final c = parser.chapterContent(
      chapterPage,
      id: 'den-sang-nguoi-ben-canh/chuong-5',
    );

    expect(c['name'], 'Chương 5'); // bỏ "#5. " dẫn đầu
    expect(c['index'], 5);
    expect(c['paragraphs'], [
      'Đoạn thứ nhất.',
      'Đoạn thứ hai, văn bản viết hoa.',
    ]);
    expect(c['prev_id'], 'den-sang-nguoi-ben-canh/chuong-4');
    expect(
      c['next_id'],
      isNull,
    ); // nút next trỏ về trang truyện, không phải chương
  });

  const menuPage = '''
<a href="https://www.tvtruyen1.com/the-loai/tat-ca/truyen-moi">Truyện mới</a>
<a href="https://www.tvtruyen1.com/the-loai/tat-ca.html" title="Tất cả">Tất cả</a>
<a href="https://www.tvtruyen1.com/the-loai/hien-dai.html" title="Truyện Hiện đại">Hiện đại</a>
<a href="https://www.tvtruyen1.com/the-loai/ngon-tinh.html" title="Ngôn Tình">Ngôn Tình</a>
<a href="https://www.tvtruyen1.com/the-loai/hien-dai.html" title="Truyện Hiện đại">Hiện đại (lặp)</a>
''';

  test(
    'thể loại lấy từ menu, bỏ "Tất cả" & lọc trùng, bỏ tiền tố "Truyện "',
    () {
      final cats = parser.categories(menuPage);

      final byId = {
        for (final c in cats) c['id'] as String: c['name'] as String,
      };
      expect(byId['hien-dai'], 'Hiện đại');
      expect(byId['ngon-tinh'], 'Ngôn Tình');
      expect(byId, isNot(contains('tat-ca')));
      expect(cats, hasLength(2)); // hien-dai xuất hiện 2 lần -> gom còn 1
    },
  );
}
