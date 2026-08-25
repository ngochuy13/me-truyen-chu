import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **IDTruyen** (`idtruyen.com`) ra `JsonMap`.
///
/// Site WordPress, id truyện/chương là đường dẫn:
/// - Danh sách & thể loại & tìm kiếm: thẻ `div.comic-item.clearfix` với tên
///   `h3.name a[title]`, ảnh `img[data-src]` (URL chứa `&amp;` cần unescape),
///   tác giả `span.author > span`, trạng thái từ `<span class="label-title
///   label-full">`.
/// - Chi tiết: `<h1 itemprop="name">` + khối `.info` (`Tác giả:`,
///   `Thể loại:` link `/the-loai/`, `Trạng thái:` `<span class=text-primary>`,
///   `Lượt xem:`) + mô tả `<div itemprop="about">`.
/// - Danh sách chương: bảng `.list-chapter table.borderless > tbody > tr`
///   với `td > a` trỏ `{slug}/{slug}-chuong-{n}-{tiêu đề}`; cột STT là số
///   chương.
/// - Nội dung chương: prose trong `<div id="chapter-c" itemprop="articleBody">`
///   (các thẻ `<p>`); điều hướng prev/next không dùng được (prev/next là
///   button, id chương của chúng không mang số đúng chuẩn).
class IdtruyenParser {
  const IdtruyenParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<div class="comic-item clearfix">(.*?)(?=<div class="comic-item clearfix">|$)',
    dotAll: true,
  );
  static final RegExp _cardLink = RegExp(
    r'<a href="[^"]*/([a-z0-9-]+)/"[^>]*title="([^"]*)"',
  );
  static final RegExp _cardImg = RegExp(r'<img[^>]*src="(https://[^"]+)"');
  static final RegExp _cardAuthor = RegExp(
    r'<span class="author">.*?<span>(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _fullLabel = RegExp(r'label-title label-full');

  /// Thẻ truyện — dùng chung cho danh sách / thể loại / tìm kiếm.
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      final block = m.group(1)!;
      final link = _cardLink.firstMatch(block);
      if (link == null) continue;
      final slug = link.group(1)!;
      if (!seen.add(slug)) continue;
      final name = HtmlText.strip(link.group(2)!);
      if (name.isEmpty) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': name,
        'author': HtmlText.strip(_cardAuthor.firstMatch(block)?.group(1) ?? ''),
        'status': _fullLabel.hasMatch(block) ? 'Hoàn thành' : '',
        'cover': _jpgImage(_cardImg.firstMatch(block)?.group(1) ?? ''),
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  /// `.info` là khối meta đầu trang: `Tác giả:`, `Thể loại:`, `Nguồn:`,
  /// `Trạng thái:`, `Lượt xem:` — **chỉ quét thể loại trong đây**, không để
  /// sidebar (cùng pattern `/the-loai/`) làm nhiễu. Kết thúc trước tiêu đề
  /// `<h1>` (xuất hiện ngay sau khối này cả trên site lẫn fixture test).
  static final RegExp _infoBox = RegExp(
    r'<div class="info">(.*?)(?=<h1 itemprop="name"|\Z)',
    dotAll: true,
  );
  static final RegExp _detailTitle = RegExp(
    r'<h1 itemprop="name"[^>]*>(.*?)</h1>',
  );
  static final RegExp _detailAuthor = RegExp(
    r'<h3>Tác giả:</h3>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _detailGenre = RegExp(
    r'href="[^"]*/the-loai/([a-z0-9-]+)/"[^>]*title="([^"]+)"',
  );
  static final RegExp _detailStatus = RegExp(
    r'<h3>Trạng thái:</h3><span class="text-primary">(.*?)</span>',
    dotAll: true,
  );
  // `Lượt xem:` là div cuối của `.info` (mốc `.list-chapter` ngay sau), nên
  // không cần (và thường không có) `</div>` đóng — bóc thẳng số.
  static final RegExp _detailViews = RegExp(
    r'<h3>Lượt xem:</h3>\s*([0-9][0-9.,]*)',
  );
  static final RegExp _detailSynopsis = RegExp(
    r'<div itemprop="about"[^>]*>(.*?)(?=<div|</div>\s*</div>)',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final info = _infoBox.firstMatch(html)?.group(1) ?? '';
    final views = _digits(_detailViews.firstMatch(info)?.group(1) ?? '');
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'author': HtmlText.strip(
        _detailAuthor.firstMatch(info)?.group(1) ?? '',
      ).replaceAll(RegExp(r'<[^>]+>'), '').trim(),
      'genres': [
        for (final m in _detailGenre.allMatches(info))
          HtmlText.strip(m.group(2)!),
      ]..removeWhere((g) => g.isEmpty),
      'status': HtmlText.strip(_detailStatus.firstMatch(info)?.group(1) ?? ''),
      'viewCount': int.tryParse(views) ?? 0,
      'synopsis': HtmlText.strip(
        _detailSynopsis.firstMatch(html)?.group(1) ?? '',
      ),
    };
  }

  // --------------------------------------------------------------- Chương

  /// Bảng `.list-chapter table.borderless > tbody > tr` đủ toàn bộ chương một
  /// lần. Cột STT là số chương; cột `Chương` là `<a>` trỏ trang chương.
  ///
  /// ⚠️ Slug chương có hai dạng lẫn nhau: `{slug}/{slug}-chuong-{n}-{tên}` và
  /// `{slug}/chuong-{n}-{tên}`. Chỉ bám cột STT để lấy số, còn id lấy từ phần
  /// path cuối của href (không cần biết tiền tố tên).
  static final RegExp _chapterRow = RegExp(
    r'<tr><td>(\d+)</td><td><a href="([^"]+)">(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _trailingSegment = RegExp(r'/([^/]+)/?$');

  /// Danh sách chương từ bảng `.list-chapter`. [bookSlug] là phần `{slug}`
  /// đứng đầu id chương (mỗi row không bắt buộc lặp nó).
  List<JsonMap> chapters(String html, {required String bookSlug}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterRow.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      final chap = _trailingSegment.firstMatch(m.group(2)!)?.group(1) ?? '';
      if (chap.isEmpty) continue;
      out.add({
        'id': '$bookSlug/$chap',
        'name': _chapterName(HtmlText.strip(m.group(3)!)),
        'index': n,
      });
    }
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div id="chapter-c"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) => {
    'id': id,
    'name': 'Chương ${_chapterIndex(id)}',
    'index': _chapterIndex(id),
    'prev_id': null,
    'next_id': null,
    'paragraphs': [
      for (final p in HtmlText.paragraphs(
        _contentBox.firstMatch(html)?.group(1) ?? '',
      ))
        p.trim(),
    ]..removeWhere((p) => p.isEmpty),
  };

  // ------------------------------------------------------------ Thể loại

  static final RegExp _navGenre = RegExp(
    r'href="[^"]*the-loai/([a-z0-9-]+)/"[^>]*>(.*?)</a>',
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _navGenre.allMatches(html))
        if (seen.add(m.group(1)!))
          {
            'id': m.group(1),
            'slug': m.group(1),
            'name': HtmlText.strip(m.group(2)!),
          },
    ];
  }

  // ------------------------------------------------------- Search (HTML)

  /// Kết quả tìm kiếm dùng đúng khuôn card `comic-item` như danh sách.
  List<JsonMap> searchResults(String html) => stories(html);

  // ------------------------------------------------------------- Tiện ích

  /// Tên chương từ text trên bảng — text dạng
  /// `Đế Bá : Chương 1: Tên (1)` (có thể lặp tên truyện ở đầu).
  static final RegExp _chapterTitle = RegExp(
    r'Chương\s+(\d+):?\s*(.*)',
    dotAll: true,
  );

  static String _chapterName(String raw) {
    final m = _chapterTitle.firstMatch(raw);
    if (m == null) return raw;
    final rest = m.group(2)?.trim() ?? '';
    return rest.isEmpty ? raw : rest;
  }

  static int _chapterIndex(String id) {
    final m = RegExp(r'chuong-(\d+)').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  /// Lọc ảnh bìa về `.jpg` thật — bìa nguồn này qua `timthumb.php?src={jpg}`,
  /// hàm này lấy đúng source ảnh gốc sau khi bóc `&amp;`/`&h=`/`&w=`/`&q=`.
  static final RegExp _srcQuery = RegExp(r'src=([^&\s]+)');

  static String _jpgImage(String raw) {
    if (raw.isEmpty) return '';
    final src = _srcQuery.firstMatch(raw)?.group(1) ?? raw;
    return src.replaceAll('&amp;', '&');
  }

  /// Bóc chữ số từ chuỗi có dấu phân tách (`349,740`) hoặc chữ `chương`.
  static String _digits(String raw) => raw.replaceAll(RegExp(r'[^\d]'), '');
}
