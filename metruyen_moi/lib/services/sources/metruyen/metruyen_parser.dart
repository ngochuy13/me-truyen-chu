import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **MeTruyen** (`metruyen.org`) ra `JsonMap`.
///
/// Theme WordPress `init-manga` — cào SSR trực tiếp:
/// - Danh sách: `/truyen/` — card `uk-panel` (ảnh bìa `img.image-3-4`, tên
///   `h3.uk-h5 > a`, button tới chương mới nhất `chuong-{n}/`).
/// - Chi tiết: `/truyen/{slug}/` — `h1` (tên), meta `Tác giả:` / `Tình trạng:`,
///   tóm tắt đầy đủ trong `#tab-overview`, mục lục `.chapter-list` (phân trang
///   `/chuong/page/{n}/` vì không render toàn bộ trên 1 trang).
/// - Chương: `/truyen/{slug}/chuong-{n}/` — nội dung trong `#chapter-content`.
class MetruyenParser {
  const MetruyenParser();

  // ------------------------------------------------------------ Danh sách

  /// Khối card trên lưới — mỗi truyện nằm trong `div.uk-panel` (ảnh bìa +
  /// tên `h3 > a` trỏ `/truyen/{slug}/`, nút dưới tới chương mới nhất).
  static final RegExp _card = RegExp(
    r'<div class="uk-panel uk-position-relative">(.*?)\n\s*</div>\s*(?:\n\s*</div>)',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(
    r'<img class="image-3-4"[^>]*src="([^"]+\.(?:png|jpe?g|webp)[^"]*)"',
  );
  static final RegExp _bookLink = RegExp(
    r'href="[^"]*/truyen/([a-z0-9-]+)/"',
  );
  static final RegExp _name = RegExp(
    r'<h3[^>]*>\s*<a class="uk-link-heading"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      // id/slug: link trong card trỏ thẳng `/truyen/{slug}/`.
      final id = _bookLink.firstMatch(m.group(1)!)?.group(1);
      if (id == null || !seen.add(id)) continue;
      out.add({
        'id': id,
        'slug': id,
        'name': HtmlText.strip(_name.firstMatch(m.group(1)!)?.group(1) ?? ''),
        'cover': _cover.firstMatch(m.group(1)!)?.group(1) ?? '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  /// Meta `Tác giả:` / `Tình trạng:` ở đầu thẻ (có thể chứa nhiều dòng nối tiếp
  /// `Nguồn:`, `Editor:`...)— bắt nguyên cụm cho tới thẻ `<br>` / kết thúc.
  static final RegExp _title = RegExp(r'<h1[^>]*>(.*?)</h1>', dotAll: true);

  /// Tóm tắt nằm trong `#tab-overview` (sau từ khoá `Giới thiệu`).
  static final RegExp _overviewBox = RegExp(
    r'<div id="tab-overview"[^>]*>(.*?)(?=<div id="tab-|</body>)',
    dotAll: true,
  );
  static final RegExp _intro = RegExp(r'Giới thiệu[:\s]*(.+?)(?=</(?:p|div)>)',
      dotAll: true);

  JsonMap story(String html, {required String id}) {
    final title = _title.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final author = _meta(html, 'Tác giả:');
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'author': author,
      'status': _meta(html, 'Tình trạng:'),
      // Tóm tắt lấy từ tab overview (đoạn sau "Giới thiệu").
      'synopsis': HtmlText.strip(_intro.firstMatch(
            _overviewBox.firstMatch(html)?.group(1) ?? '',
          )?.group(1) ??
          ''),
      'cover': _cover.firstMatch(html)?.group(1) ?? '',
    };
  }

  /// Đọc một dòng meta `Nhãn: Giá trị` — các meta nối tiếp nhau trong cùng dòng
  /// (`Tác giả: X Tình trạng: Y ...`) nên giá trị dừng ở nhãn kế (`\S+:`, chịu
  /// được ký tự Unicode như `Nguồn:` — `\w` ASCII sẽ bỏ sót).
  static String? _meta(String html, String label) {
    final m = RegExp(
      RegExp.escape(label) + r'\s*(.*?)\s+(?=\S+:)',
      dotAll: true,
    ).firstMatch(html);
    if (m == null) return null;
    final v = m.group(1)!.trim();
    return v.isEmpty ? null : v;
  }

  // --------------------------------------------------------------- Chương

  /// Mục lục chỉ render một trang tại một thời điểm; mỗi chương là
  /// `div.chapter-item` với `a[href=".../chuong-{n}/"]` + `<h3>` tên.
  static final RegExp _chapterLink = RegExp(
    r'class="chapter-item"[^>]*>\s*<a[^>]+href="[^"]*/chuong-(\d+)/"[^>]*>.*?<h3[^>]*>(.*?)</h3>',
    dotAll: true,
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      out.add({
        'id': '$bookId/chuong-${m.group(1)}',
        'name': HtmlText.strip(m.group(2)!),
        'index': n,
      });
    }
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung: toàn bộ `div#chapter-content` + chuỗi `<p>`.
  static final RegExp _contentBox = RegExp(
    r'<div id="chapter-content"[^>]*>(.*?)(?=<nav|<div class="uk-article-meta|<footer|</body>)',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html)?.group(1);
    final paragraphs = box == null
        ? const <String>[]
        : HtmlText
              .paragraphs(box)
              .where((p) => p.length > 5)
              .toList();
    return {
      'id': id,
      'name': '',
      'index': _chapterIndex(id),
      'prev_id': null,
      'next_id': null,
      'paragraphs': paragraphs,
    };
  }

  // ------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
