import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Truyện Chữ Vip** (`truyenchuvip.com`) ra `JsonMap`.
///
/// Site WordPress SSR (theme vthinktech):
/// - Danh sách: các `<a href=".../{slug}/"><h5 class="post-title">{tên}</h5></a>`
///   kèm ảnh bìa trong `.box-image`.
/// - Chi tiết: `<h1 class="post-title">`, `Tác giả`, `Thể loại`,
///   `Trạng thái` (`.completed`), `.post_excerpt` (cốt truyện), ảnh bìa.
/// - Chương: các `<a href=".../{slug}-{n}/"><h5 class="post-title">Chương {n}</h5></a>`
///   trên trang chi tiết.
/// - Nội dung: `<div class="single-content">` chứa các `<p>` (đoạn đầu là tiêu đề
///   chương — parser bỏ đi).
class TruyenChuVipParser {
  const TruyenChuVipParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<a href="https://truyenchuvip\.com/([^"/]+)/"[^>]*>\s*<h5 class="post-title">(.*?)</h5>',
    dotAll: true,
  );

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    final cards = _card.allMatches(html).toList();
    for (var k = 0; k < cards.length; k++) {
      final m = cards[k];
      final slug = m.group(1)!;
      if (seen.contains(slug)) continue;
      seen.add(slug);
      // Ảnh bìa: `<img>` nằm trong khối `.box-image` ngay trước thẻ title của
      // cùng card — quét ngược từ vị trí hiện tại để không nuốt ảnh card khác.
      final cover = _coverBefore(html, cards[k].start);
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.strip(m.group(2)!),
        'author': '',
        'genres': const <String>[],
        'status': '',
        'chapterCount': 0,
        'cover': cover,
      });
    }
    return out;
  }

  String _coverBefore(String html, int at) {
    final box = html.lastIndexOf('class="box-image"', at);
    if (box < 0) return '';
    final img = RegExp(
      r'<img src="([^"]+)"',
    ).firstMatch(html.substring(box, at))?.group(1);
    return img ?? '';
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1 class="post-title">\s*(.*?)\s*</h1>',
    dotAll: true,
  );
  static final RegExp _author = RegExp(r'Tác giả:\s*([^<]+?)</span>');
  static final RegExp _genre = RegExp(r'Thể loại:\s*([^<]+?)</span>');
  static final RegExp _status = RegExp(
    r'<span>Trạng thái:</span>\s*<span class="[^"]*">([^<]+?)</span>',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(
    r'<div class="box-image">\s*<img src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _synopsis = RegExp(
    r'<div class="post_excerpt">(.*?)(?:</div>\s*){2}',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'author': HtmlText.strip(_author.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final g in (HtmlText.strip(
          _genre.firstMatch(html)?.group(1) ?? '',
        ).split(',')))
          g.trim(),
      ]..removeWhere((g) => g.isEmpty),
      'status': HtmlText.strip(_status.firstMatch(html)?.group(1) ?? ''),
      'cover': _cover.firstMatch(html)?.group(1) ?? '',
      'synopsis': HtmlText.strip(_synopsis.firstMatch(html)?.group(1) ?? ''),
      'views': 0,
    };
  }

  // --------------------------------------------------------------- Chương

  static final RegExp _chapterCard = RegExp(
    r'<a href="https://truyenchuvip\.com/([a-z0-9-]+?)-(\d+)/">\s*<h5 class="post-title">(.*?)</h5>',
    dotAll: true,
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterCard.allMatches(html)) {
      final n = int.tryParse(m.group(2)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      // Chương truyện URL là `/{story}-{n}/`; id app thêm tiền tố bookId để
      // tách được [ChapterContent.bookId] (`dao-tinh/dao-tinh-1`).
      out.add({
        'id': '$bookId/${m.group(1)!}-$n',
        'name': HtmlText.strip(m.group(3)!),
        'index': n,
      });
    }
    out.sort(
      (a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])),
    );
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Khối chữ của chương: `<div class="single-content">...<p>...</p>...</div>`.
  /// Không chứa `<div>` lồng nên `</div>` đầu tiên là khép — lấy tới đó.
  /// Đoạn đầu tiên là tiêu đề chương ("Chương {n}: {tên}") — parser bỏ đi.
  static final RegExp _contentBox = RegExp(
    r'<div class="single-content">(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html)?.group(1);
    if (box == null) {
      return {
        'id': id,
        'name': '',
        'index': _chapterIndex(id),
        'paragraphs': const <String>[],
      };
    }
    final paragraphs = HtmlText.paragraphs(
      box,
    ).where((p) => p.length > 5).toList();
    if (paragraphs.isNotEmpty && paragraphs.first.startsWith('Chương')) {
      paragraphs.removeAt(0);
    }
    return {
      'id': id,
      'name': '',
      'index': _chapterIndex(id),
      'prev_id': null,
      'next_id': null,
      'paragraphs': paragraphs,
    };
  }

  // ------------------------------------------------------------ Thể loại

  /// Menu thể loại: `<a href=".../category/{slug}/">{tên}</a>` (loại bỏ nhóm
  /// quản trị như `the-loai-truyen-2`, `test-`).
  static final RegExp _genreNav = RegExp(
    r'href="[^"]*/category/([a-z0-9-]+)/"[^>]*>\s*([^<]+?)\s*</a>',
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!) && !_isAdminCategory(m.group(1)!))
          {
            'id': m.group(1),
            'slug': m.group(1),
            'name': HtmlText.strip(m.group(2)!),
          },
    ];
  }

  bool _isAdminCategory(String slug) =>
      slug.startsWith('test') || slug == 'the-loai-truyen-2' || slug == 'lcnha';

  // ------------------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'-(\d+)$').firstMatch(id)?.group(1) ?? '') ?? 0;
}
