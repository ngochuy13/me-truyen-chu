import '../../json.dart';
import '../../source/html_text.dart';
import 'yeutruyen_site.dart';

/// Cào HTML của **yeutruyen.me** ra `JsonMap` để mapper dùng chung một đường với
/// các nguồn khác. Site là WordPress theme **UIkit tự chế** (child `pntoday`),
/// không phải Madara — khuôn đánh dấu khác hẳn nên parser riêng, không dùng
/// chung được.
///
/// Những mốc ổn định (bám class/cấu trúc theme chứ không bám text):
/// - Danh sách (home / thể loại / sắp xếp / tìm kiếm): mỗi truyện là một
///   `div.uk-cover-container` với `a.uk-position-cover` (link truyện), ảnh
///   `img.slider-image[data-src]`, tên trong `.de-cu-title`, chương mới nhất
///   trong `.chap-title`, trạng thái trong `span.tien_to.trang_thai_*`.
/// - Chi tiết: `h1 a.title-truyen` (tên), `div.image-truyen img[data-src]`
///   (bìa), `ul.info-truyen` (thể loại + trạng thái), khối `.noi-dung` (tóm tắt).
/// - Danh sách chương: `div.list a.chap-title` — `{slug}/chuong-{n}`.
/// - Nội dung chương: `div.uk-width-1-1.reading > p`.
///
/// ⚠️ Site không có "trang 404 thật": URL chương sai trả 404, nhưng URL truyện
/// sai trả trang khác hợp lệ. Mọi hàm chịu được "HTML hợp lệ nhưng thiếu dữ
/// liệu cần" -> trả rỗng thay vì ném lỗi.
class YeuTruyenParser {
  final YeuTruyenSite site;

  YeuTruyenParser(this.site);

  /// Khối một truyện — mỗi `div.uk-cover-container` là một thẻ trên mọi trang
  /// danh sách (grid footer đôi khi lồng thêm ảnh nhỏ cũng mang class này, nhưng
  /// chỉ khối có `a.uk-position-cover` + `.de-cu-title` mới là một mục truyện).
  static final RegExp _card = RegExp(
    r'<div[^>]*class="[^"]*uk-cover-container[^"]*"[^>]*>(.*?)'
    r'(?=<div[^>]*class="[^"]*uk-cover-container|$)',
    dotAll: true,
  );

  /// Link truyện — `a.uk-position-cover` trỏ `/{slug}/`.
  static final RegExp _bookLink = RegExp(
    r'<a[^>]*class="[^"]*uk-position-cover[^"]*"[^>]*href="[^"]*/([a-z0-9-]+)/"',
  );

  /// Tên truyện — trong `.de-cu-title`. Trang thể loại/sắp xếp thường kèm
  /// `.chap-title` (chương mới nhất), trang chủ thì không — dừng ở `</h3>`.
  static final RegExp _name = RegExp(
    r'class="de-cu-title">(.*?)</h3>',
    dotAll: true,
  );

  /// Ảnh bìa — `img.slider-image`, trang dùng `data-src` (lazy) và để `data-src`
  /// TRƯỚC `class` (khác vị trí thường thấy) nên thử đủ thứ tự thuộc tính.
  static final RegExp _coverClassFirst = RegExp(
    r'<img[^>]*class="[^"]*slider-image[^"]*"[^>]*(?:data-src|src)="([^"]+)"',
  );
  static final RegExp _coverSrcFirst = RegExp(
    r'<img[^>]*(?:data-src|src)="([^"]+)"[^>]*class="[^"]*slider-image[^"]*"',
  );

  /// Số chương mới nhất ghi trên thẻ — `Chương {n}`.
  static final RegExp _latest = RegExp(r'Chương\s+(\d+)');

  /// Trạng thái — `span.tien_to.trang_thai_full` (Full) / `_dang_ra` / ...
  static final RegExp _status = RegExp(
    r'class="tien_to trang_thai_([a-z_]+)"',
  );

  // ---- Chi tiết ----
  static final RegExp _detailName = RegExp(
    r'<h1[^>]*>\s*<a[^>]*class="[^"]*title-truyen[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  /// Khối `Thể Loại` của trang chi tiết.
  static final RegExp _genreBlock = RegExp(
    r'<b>Thể Loại:</b>(.*?)(?=</li>)',
    dotAll: true,
  );
  static final RegExp _anchorText = RegExp(r'<a[^>]*>(.*?)</a>', dotAll: true);
  static final RegExp _statusDetail = RegExp(
    r'<b>Trạng Thái:</b>\s*([^<]+)',
  );
  static final RegExp _synopsis = RegExp(
    r'class="noi-dung"\s*>(.*?)</div>',
    dotAll: true,
  );

  // ---- Chương ----
  static final RegExp _chapter = RegExp(
    r'<a[^>]*class="chap-title"[^>]*href="[^"]*/([a-z0-9-]+/chuong-\d+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _chapterNum = RegExp(r'chuong-(\d+)');

  // ---- Nội dung chương ----
  // Khối `reading` chỉ chứa `<p>` phẳng, đóng bằng `</div>` rồi tới khối điều
  // hướng `chap-nav` (đôi khi có `<script>` quảng cáo chèn giữa).
  static final RegExp _reading = RegExp(
    r'class="uk-width-1-1 reading"[^>]*>(.*?)(?=</div>\s*(?:<script\b.*?</script>\s*)?<div[^>]*class="[^"]*chap-nav)',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(
    r'class="chapter-title"[^>]*>(.*?)<',
    dotAll: true,
  );
  static final RegExp _nextLink = RegExp(
    r'id="next_chap"[^>]*href="([^"]+)"',
  );
  static final RegExp _prevLink = RegExp(
    r'id="prev_chap"[^>]*href="([^"]+)"',
  );
  static final RegExp _chapPath = RegExp(r'/([a-z0-9-]+/chuong-\d+)');

  // ---- Thể loại ----
  static final RegExp _catItem = RegExp(
    r'<li class="cat-item">\s*<a[^>]*href="/([a-z0-9-]+)"[^>]*>.*?>\s*([^<]+)</a>',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách (home / thể loại / sắp xếp / tìm kiếm).
  List<JsonMap> stories(String html) {
    final result = <JsonMap>[];
    for (final card in _card.allMatches(html)) {
      final body = card.group(1)!;
      final link = _bookLink.firstMatch(body);
      if (link == null) continue; // khối footer/ảnh lồng, không phải mục truyện
      final rawName = _name.firstMatch(body)?.group(1) ?? '';
      final name = _clean(_nameText(rawName));
      if (name.isEmpty) continue;
      final latest = _latest.firstMatch(body);
      result.add({
        'id': link.group(1),
        'slug': link.group(1),
        'name': name,
        'cover': _cover(body),
        'latest': latest == null ? 0 : int.parse(latest.group(1)!),
        'status': _statusName(_status.firstMatch(body)?.group(1) ?? ''),
      });
    }
    return result;
  }

  /// Chi tiết truyện — id là slug.
  JsonMap story(String html, {required String fallbackId}) {
    final genreBlock = _genreBlock.firstMatch(html)?.group(1) ?? '';
    final genres = [
      for (final m in _anchorText.allMatches(genreBlock)) _clean(m.group(1)!),
    ]..removeWhere((g) => g.isEmpty);
    return {
      'id': fallbackId,
      'slug': fallbackId,
      'name': _clean(_detailName.firstMatch(html)?.group(1) ?? ''),
      'author': _author(html),
      'genres': genres,
      'status': _clean(_statusDetail.firstMatch(html)?.group(1) ?? ''),
      'cover': _cover(html),
      'synopsis': _clean(_synopsis.firstMatch(html)?.group(1) ?? ''),
      'latest': 0,
    };
  }

  /// Danh sách chương — `div.list a.chap-title`, id `{slug}/chuong-{n}`.
  List<JsonMap> chapters(String html, {required String storyId}) {
    final result = <JsonMap>[];
    for (final m in _chapter.allMatches(html)) {
      final path = m.group(1)!;
      final num = int.tryParse(_chapterNum.firstMatch(path)?.group(1) ?? '') ?? 0;
      if (num == 0) continue;
      result.add({
        'id': path,
        'name': _clean(m.group(2)!),
        'index': num,
      });
    }
    return result..sort((x, y) => (x['index'] as int).compareTo(y['index'] as int));
  }

  /// Nội dung chương — `div.reading > p`.
  JsonMap chapterContent(String html, {required String storyId}) {
    final box = _reading.firstMatch(html);
    final paragraphs = HtmlText.paragraphs(box?.group(1) ?? '');
    return {
      'id': '',
      'name': _clean(_chapterTitle.firstMatch(html)?.group(1) ?? ''),
      'index': 0,
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': _navId(_prevLink.firstMatch(html)?.group(1), storyId),
      'next_id': _navId(_nextLink.firstMatch(html)?.group(1), storyId),
    };
  }

  /// Thể loại từ sidebar "danh mục" ở trang chủ — `/nguoc`, `/ngon-tinh`...
  List<JsonMap> categories(String html) => [
    for (final m in _catItem.allMatches(html))
      {'id': m.group(1), 'slug': m.group(1), 'name': _clean(m.group(2)!)},
  ];

  // ------------------------------------------------------------- Tiện ích

  /// Ảnh bìa — thử đủ thứ tự `data-src`/`src` so với `class`.
  static String _cover(String html) {
    final m = _coverClassFirst.firstMatch(html) ?? _coverSrcFirst.firstMatch(html);
    return m?.group(1) ?? '';
  }

  /// Tên truyện — bỏ phần `.chap-title` (chương mới nhất) khỏi khối tên.
  static String _nameText(String raw) =>
      raw.replaceAll(_chapTitleDiv, '');
  static final RegExp _chapTitleDiv = RegExp(
    r'<div class="chap-title".*?</div>',
    dotAll: true,
  );

  /// Tác giả — site không map tác giả cho nhiều truyện (chỉ báo `uploader`),
  /// nên trả rỗng là phổ biến; trang chi tiết cũng không có author riêng.
  String _author(String html) {
    // Mốc cuối cùng trước khối thể loại: `<b>(?:Tác giả|Author):</b> ...`
    final m = RegExp(
      r'<b>(?:Tác giả|Tác Giả|Author):</b>\s*(.*?)<',
      dotAll: true,
    ).firstMatch(html);
    return m == null ? '' : _clean(m.group(1)!);
  }

  /// Map nhãn trạng thái `tien_to` sang chữ tiếng Việt của app.
  String _statusName(String raw) {
    switch (raw.toLowerCase()) {
      case 'full':
      case 'hoan':
        return 'Hoàn thành';
      case 'dang_ra':
        return 'Đang ra';
      default:
        return '';
    }
  }

  static String? _navId(String? url, String storyId) {
    if (url == null) return null;
    final m = _chapPath.firstMatch(url);
    if (m == null) return null;
    return m.group(1);
  }

  static String _clean(String raw) =>
      HtmlText.strip(raw.replaceAll(RegExp(r'\s+'), ' '));
}
