import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Truyện Full Live** (`truyenfull.live`) ra `JsonMap`.
///
/// Site SSR thuần (họ truyenfull):
/// - Danh sách: mỗi truyện là `<div class="row" itemscope ...Book>` chứa
///   `.truyen-title` (tên + link `/{slug}/`), `.author` (tác giả),
///   `.label-full/.label-new` (trạng thái), `.lazyimg[data-image]` (bìa) và
///   link `/{slug}/chuong-{n}` (chương mới nhất).
/// - Chi tiết: `<h1>/<h3 .truyen-title>` (tên), `itemprop="author"` (tác giả),
///   `Trạng thái:` + `<span class="...">Full/Đang ra</span>`, thể loại
///   `/the-loai/{slug}/`, cốt truyện `itemprop="description"` (đoạn `<p>`).
/// - Chương: các `<a href=".../{slug}/chuong-{n}/">` trên trang chi tiết.
/// - Nội dung chương: `<p class="mt-5 font-normal">` trên trang chương.
class TruyenFullLiveParser {
  const TruyenFullLiveParser();

  // ------------------------------------------------------------ Danh sách

  /// Mỗi truyện mở bằng `<div class="row" itemscope ...Book>`; bên trong là
  /// các `col-xs-*` lồng nhau nên không thể cân bằng div bằng regex — thay vào
  /// đó split cả trang theo tag mở này, mỗi phân đoạn sau nó là đúng một card.
  static final RegExp _cardOpen = RegExp(
    r'<div\s+class="row"\s+itemscope\s+itemtype="https://schema.org/Book">',
  );
  static final RegExp _title = RegExp(
    r'<h3\s+class="[^"]*truyen-title[^"]*"[^>]*>\s*<a\s+href="[^"]*/([a-z0-9-]+)/"[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _author = RegExp(
    r'<span\s+class="author"[^>]*>\s*<span[^>]*></span>\s*([^<]+)',
    dotAll: true,
  );
  static final RegExp _full = RegExp(r'label-title\s+label-full');
  static final RegExp _new = RegExp(r'label-title\s+label-new');
  static final RegExp _cover = RegExp(
    r'data-image="([^"]+)"',
  );
  static final RegExp _latestChapter = RegExp(
    r'</?a[^>]*>(?:(?!</a>).)*?/chuong-(\d+)/',
    dotAll: true,
  );

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final card in html.split(_cardOpen).skip(1)) {
      final t = _title.firstMatch(card);
      if (t == null) continue;
      final slug = t.group(1)!;
      if (!seen.add(slug)) continue;
      final status = _full.hasMatch(card)
          ? 'Hoàn thành'
          : (_new.hasMatch(card) ? 'Đang ra' : '');
      final latest = int.tryParse(
            _latestChapter.firstMatch(card)?.group(1) ?? '',
          ) ??
          0;
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.strip(t.group(2)!),
        'author': HtmlText.strip(_author.firstMatch(card)?.group(1) ?? ''),
        'chapterCount': 0,
        'latest': latest,
        'status': status,
        'genres': const <String>[],
        'cover': _cover.firstMatch(card)?.group(1) ?? '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h3\s+class="title"\s+itemprop="name">(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _detailAuthor = RegExp(
    r'<a\s+itemprop="author"\s+href="[^"]*"[^>]*title="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _statusBox = RegExp(
    r'<h3>Trạng thái:</h3>\s*<span\s+class="[^"]*"[^>]*>\s*([^<]+)',
    dotAll: true,
  );
  static final RegExp _genreLink = RegExp(
    r'href="[^"]*/the-loai/([a-z0-9-]+)/"[^>]*>([^<]+)<',
  );
  static final RegExp _synopsis = RegExp(
    r'itemprop="description"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(
    r'<p\s+class="mt-5\s+font-normal"[^>]*>(.*?)</p>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final synopsisBox = _synopsis.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'author': HtmlText.strip(_detailAuthor.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final m in _genreLink.allMatches(html))
          HtmlText.strip(m.group(2)!),
      ]..removeWhere((g) => g.isEmpty),
      'status': HtmlText.strip(_statusBox.firstMatch(html)?.group(1) ?? ''),
      'synopsis': [
        for (final p in _paragraph.allMatches(synopsisBox?.group(1) ?? ''))
          HtmlText.strip(p.group(1)!),
      ].join('\n'),
      'views': 0,
    };
  }

  // --------------------------------------------------------------- Chương

  /// Các `<a href=".../{slug}/chuong-{n}/">` trên trang chi tiết.
  static final RegExp _chapterLink = RegExp(
    r'/(?:[a-z0-9-]+/)?chuong-(\d+)/',
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      out.add({'id': '$bookId/chuong-$n', 'name': 'Chương $n', 'index': n});
    }
    out.sort((a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])));
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung chương là các `<p>...</p>` thuần (không class riêng) nằm trong
  /// khối `id="chapter-c"`. Template chỉ dùng `<p>` cho đoạn văn nội dung, nên
  /// bóc thẳng toàn trang rồi lọc đoạn ngắn (nav/menu không phải `<p>`).
  static final RegExp _plainParagraph = RegExp(r'<p>(.*?)</p>', dotAll: true);

  JsonMap chapterContent(String html, {required String id}) {
    final paragraphs = <String>[];
    for (final p in _plainParagraph.allMatches(html)) {
      final text = HtmlText.strip(p.group(1)!);
      if (text.length > 5) paragraphs.add(text);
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

  static final RegExp _genreNav = RegExp(
    r'href="[^"]*/the-loai/([a-z0-9-]+)/"[^>]*>\s*([^<]+?)\s*</a>',
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {
            'id': m.group(1),
            'slug': m.group(1),
            'name': HtmlText.strip(m.group(2)!),
          },
    ];
  }

  // ------------------------------------------------------- Search (HTML)

  List<JsonMap> searchResults(String html) => stories(html);

  // ------------------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
