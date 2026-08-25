import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyenchu.top** ra `JsonMap`.
///
/// Theme `vdtnovel`, WordPress SSR. Id truyện là **slug**; id chương là
/// `{slug}/chuong-{n}` (số chương trong id). Id post (để hỏi AJAX danh sách
/// chương dài) lấy từ `<input id="id_post" value="...">`.
///
/// Hai khuôn thẻ danh sách:
/// - Trang chủ: `div.item[itemscope]` với `h3 itemprop="name"` (tên đặt trong
///   `div.title`), bìa `img[itemprop=image]`.
/// - Thể loại / tìm kiếm: `div.row[itemscope]` với `h3.truyen-title
///   itemprop=name`, tác giả `span.author[itemprop=author]`, chương mới nhất
///   `div.col-xs-2.text-info > a`.
class TruyenChuTopParser {
  const TruyenChuTopParser();

  // ------------------------------------------------------------ Danh sách

  /// Card kiểu trang chủ: `div.item[itemscope][itemtype=Book] > a[itemprop=url]`
  /// với tên trong `div.title > h3[itemprop=name]`.
  static final RegExp _homeCard = RegExp(
    r'<div class="item[^"]*"[^>]*itemscope[^>]*>(.*?)(?=<div class="item|$)',
    dotAll: true,
  );
  static final RegExp _homeTitle = RegExp(
    r'<a[^>]*href="https://[^/]*/([^/]+)/"[^>]*itemprop="url">'
    r'.*?<div class="title"><h3[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _homeCover = RegExp(
    r'<img[^>]*itemprop="image"[^>]*src="([^"]+)"',
    dotAll: true,
  );

  /// Card kiểu thể loại / tìm kiếm: `div.row[itemscope][itemtype=Book]` với
  /// `h3.truyen-title itemprop=name`.
  static final RegExp _rowCard = RegExp(
    r'<div class="row"[^>]*itemscope[^>]*>(.*?)(?=<div class="row"[^>]*itemscope|$)',
    dotAll: true,
  );
  static final RegExp _rowTitle = RegExp(
    r'<h3 class="truyen-title"[^>]*itemprop="name"[^>]*>\s*<a[^>]*href="https://[^/]*/([^/]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  // `span.author` có thể bọc icon `<span class="glyphicon"></span>` trước tên.
  static final RegExp _rowAuthor = RegExp(
    r'<span class="author"[^>]*itemprop="author"[^>]*>'
    r'(?:<span[^>]*></span>\s*)?(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _rowCover = RegExp(
    r'<img[^>]*src="([^"]+)"[^>]*class="cover"',
    dotAll: true,
  );
  static final RegExp _rowLatest = RegExp(
    r'<a href="https://[^/]*/[^/]+/chuong-(\d+)">',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách. Trang lạ (soft 404 -> trả trang chủ)
  /// vẫn bonus danh sách trang chủ — dùng chung [stories] cho cả hai khuôn.
  List<JsonMap> stories(String html) {
    if (html.length < 200) return const []; // soft 404 body tí xíu
    final out = <JsonMap>[];
    for (final m in _homeCard.allMatches(html)) {
      final s = _homeStory(m.group(1)!);
      if (s.isNotEmpty) out.add(s);
    }
    for (final m in _rowCard.allMatches(html)) {
      final s = _rowStory(m.group(1)!);
      if (s.isNotEmpty) out.add(s);
    }
    return out;
  }

  JsonMap _homeStory(String block) {
    final t = _homeTitle.firstMatch(block);
    if (t == null) return const {};
    return {
      'id': t.group(1)!,
      'slug': t.group(1)!,
      'name': HtmlText.strip(t.group(2)!),
      'cover': _homeCover.firstMatch(block)?.group(1) ?? '',
      'author': '',
      'latest': 0,
    };
  }

  JsonMap _rowStory(String block) {
    final t = _rowTitle.firstMatch(block);
    if (t == null) return const {};
    final latest = _rowLatest.firstMatch(block);
    return {
      'id': t.group(1)!,
      'slug': t.group(1)!,
      'name': HtmlText.strip(t.group(2)!),
      'author': _rowAuthor.firstMatch(block) == null
          ? ''
          : HtmlText.strip(_rowAuthor.firstMatch(block)!.group(1)!),
      'cover': _rowCover.firstMatch(block)?.group(1) ?? '',
      'latest': latest == null ? 0 : int.parse(latest.group(1)!),
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailName = RegExp(
    r'<h3 class="title"[^>]*itemprop="name"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _postId = RegExp(r'id="id_post"[^>]*value="(\d+)"');
  static final RegExp _authorInfo = RegExp(
    r'Tác giả:</h3>\s*<a[^>]*itemprop="author"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genreInfo = RegExp(
    r'<a itemprop="genre"[^>]*href="https://[^/]*/category/([a-z0-9-]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _statusInfo = RegExp(
    r'<span class="label[^"]*label-info[^"]*">(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _chapterCountInfo = RegExp(
    r'<span class="label[^"]*label-success[^"]*"[^>]*>\s*(\d+)\s*Chương',
    dotAll: true,
  );
  static final RegExp _detailCover = RegExp(
    r'<img[^>]*src="([^"]+)"[^>]*itemprop="image"',
    dotAll: true,
  );
  static final RegExp _synopsis = RegExp(
    r'id="gioi-thieu-truyen"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/{slug}/` — có cả id post (cho AJAX) và số
  /// chương từ badge.
  JsonMap story(String html, {required String id}) {
    if (!html.contains('itemtype="https://schema.org/Book"')) {
      return const {}; // soft 404
    }
    final count = _chapterCountInfo.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': _group(_detailName.firstMatch(html)),
      'author': _authorInfo.firstMatch(html) == null
          ? ''
          : HtmlText.strip(_authorInfo.firstMatch(html)!.group(1)!),
      'author_id': '',
      'cover': _detailCover.firstMatch(html)?.group(1) ?? '',
      'status': _group(_statusInfo.firstMatch(html)),
      'genres': _genreInfo
          .allMatches(html)
          .map((m) => HtmlText.strip(m.group(2)!))
          .toSet()
          .toList(),
      'chapters': count == null ? 0 : int.tryParse(count.group(1)!) ?? 0,
      'post_id': _postId.firstMatch(html)?.group(1) ?? '',
      'synopsis': _group(_synopsis.firstMatch(html), multiline: true),
    };
  }

  // ------------------------------------------------- Danh sách chương

  static final RegExp _chapterLink = RegExp(
    r'<a href="https://[^/]*/([^/]+)/chuong-(\d+)/?">.*?'
    r'<span class="chapter-text">(.*?)</span>',
    dotAll: true,
  );

  /// Danh sách chương từ HTML trang chi tiết (50 chương đầu) **hoặc** từ
  /// `list_chap` của AJAX — cùng khuôn `<li><a href=".../{slug}/chuong-{n}/">`.
  List<JsonMap> chapters(String html) => [
    for (final m in _chapterLink.allMatches(html))
      {
        'id': '${m.group(1)}/chuong-${m.group(2)}',
        'index': int.tryParse(m.group(2)!) ?? 0,
        'name': HtmlText.strip(m.group(3)!),
      },
  ];

  /// Bóc id post từ trang chi tiết; rỗng nếu không thấy (không cần AJAX).
  String postId(String html) => _postId.firstMatch(html)?.group(1) ?? '';

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentRegion = RegExp(
    r'id="chapter-c"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(
    r'<h2>\s*<a[^>]*class="chapter-title"[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _nextNav = RegExp(
    r'id="next_chap"[^>]*href="([^"]*)"|href="([^"]*)"[^>]*id="next_chap"',
  );
  static final RegExp _prevNav = RegExp(
    r'id="prev_chap"[^>]*href="([^"]*)"|href="([^"]*)"[^>]*id="prev_chap"',
  );

  /// Nội dung chương từ trang `/{slug}/chuong-{n}/`.
  ///
  /// Nội dung thật ngắt dòng bằng `<br>` (không có `<p>`), nên đọc khối
  /// `#chapter-c` rồi để [HtmlText.paragraphs] tách — cũng giải mã mọi thực thể.
  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    final next = _navId(_nextNav.firstMatch(html));
    final prev = _navId(_prevNav.firstMatch(html));
    return {
      'id': id,
      'index': _indexFromId(id),
      'name': _group(_chapterTitle.firstMatch(html)),
      'book_id': id.split('/').first,
      'prev_id': prev,
      'next_id': next,
      'paragraphs': region == null
          ? const <String>[]
          : HtmlText.paragraphs(region.group(1)!),
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _catLink = RegExp(
    r'href="https://[^/]*/category/([a-z0-9-]+)/"[^>]*title="([^"]*)"',
  );

  /// Thể loại lấy từ menu "Thể loại" trang chủ.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _catLink.allMatches(html)) {
      final id = m.group(1)!;
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': HtmlText.strip(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích

  String? _navId(RegExpMatch? m) {
    if (m == null) return null;
    final href = (m.group(1) ?? m.group(2)) ?? '';
    if (href.isEmpty || href.startsWith('javascript')) return null;
    return href;
  }

  static int _indexFromId(String id) {
    final m = RegExp(r'/chuong-(\d+)$').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String _group(RegExpMatch? m, {bool multiline = false}) {
    if (m == null) return '';
    final raw = m.group(1) ?? '';
    return multiline
        ? HtmlText.paragraphs(raw).join('\n')
        : HtmlText.strip(raw);
  }
}
