import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyenyy.mobi** ra `JsonMap`.
///
/// WordPress render server, cấu trúc khối danh sách giống dòng truyenfull
/// (`h3.truyen-title`, `itemprop="author"`, `.latest-chapter`) nhưng **không** gắn
/// `itemtype="schema.org/Book"` và id chương là số nguyên (`/{slug}/{id}/`) chứ
/// không phải `chuong-{n}` — nên không tái dùng engine truyenfull.
///
/// Cấu trúc chính:
/// - Danh sách (mới cập nhật / tag / tác giả / tìm kiếm): `div.row[itemscope]`,
///   tựa `h3.truyen-title > a[href=/tieu-thuyet/{slug}/]`, tác giả
///   `span.author[itemprop=author]`.
/// - Detail `/tieu-thuyet/{slug}/`: tác giả `itemprop="author"`, thể loại
///   `itemprop="genre"`, trạng thái `Trạng thái:`, `Độ dài: N chương`, tóm tắt
///   `.desc-text`, danh sách chương trong `#list-chapter`.
/// - Chương `/{slug}/{id}/`: nội dung các `<p>` trong `#chapter-c` (bỏ quảng cáo
///   `.ads`), nav `#prev_chap` / `#next_chap`.
class TruyenYyParser {
  const TruyenYyParser();

  static final RegExp _row = RegExp(
    r'<div class="row" itemscope[^>]*>(.*?)(?=<div class="row" itemscope|$)',
    dotAll: true,
  );
  static final RegExp _titleLink = RegExp(
    r'<h3 class="truyen-title"[^>]*itemprop="name"[^>]*>\s*<a[^>]*href="https://[^/]*/tieu-thuyet/([^"/]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(
    r'<img[^>]*src="([^"]+)"[^>]*class="cover"',
    dotAll: true,
  );
  static final RegExp _author = RegExp(
    r'itemprop="author"[^>]*>(?:\s*<[a-z]+[^>]*>\s*</[a-z]+>)*(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _latestHref = RegExp(
    r'class="latest-chapter"[^>]*>.*?href="https://[^/]*/([^"]+)"\s*title="Chương (\d+)"',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách. Trả rỗng nếu trang lạ (soft 404).
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    for (final m in _row.allMatches(html)) {
      final s = _storyFromBlock(m.group(1)!);
      if (s.isNotEmpty) out.add(s);
    }
    return out;
  }

  JsonMap _storyFromBlock(String block) {
    final title = _titleLink.firstMatch(block);
    if (title == null) return const {};
    final author = _author.firstMatch(block);
    final latest = _latestHref.firstMatch(block);
    return {
      'id': title.group(1)!,
      'slug': title.group(1)!,
      'name': HtmlText.strip(title.group(2)!),
      'author': author == null ? '' : _authorName(author.group(1)!),
      'cover': _cover.firstMatch(block)?.group(1) ?? '',
      'latest': latest == null ? 0 : int.parse(latest.group(2)!),
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _name = RegExp(
    r'<h1[^>]*itemprop="name"[^>]*>\s*<a[^>]*>(.*?)</a>\s*</h1>'
    r'|<h1[^>]*>\s*<a class="truyen-title"[^>]*>(.*?)</a>\s*</h1>',
    dotAll: true,
  );
  static final RegExp _info = RegExp(
    r'<div class="info">(.*?)(?=<div class="rate|<div class="desc|<div class="col-)',
    dotAll: true,
  );
  static final RegExp _authorDetail = RegExp(
    r'<div itemprop="author"[^>]*>.*?Tác giả:</h3>\s*<a[^>]*href="https://[^/]*/tac-gia/([^"/]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genre = RegExp(
    r'itemprop="genre"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _status = RegExp(
    r'Trạng thái:</h3>\s*<span[^>]*>(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _chapterCount = RegExp(
    r'Độ dài:</h3>\s*<span[^>]*>\s*<span[^>]*id="totalChapter"[^>]*>(\d+)</span>\s*chương',
    dotAll: true,
  );
  static final RegExp _descText = RegExp(
    r'<div class="desc-text[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final name = _name.firstMatch(html);
    if (name == null) return const {}; // soft 404
    final info = _info.firstMatch(html)?.group(1) ?? '';
    final author = _authorDetail.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(name.group(1) ?? name.group(2) ?? ''),
      'author': author == null
          ? ''
          : HtmlText.strip(_authorName(author.group(2)!)),
      'author_id': author?.group(1) ?? '',
      'cover':
          RegExp(r'<img[^>]+src="([^"]+)"[^>]*class="[^"]*cover"')
              .firstMatch(html)
              ?.group(1),
      'status': _group(_status.firstMatch(info)),
      'genres': _genre
          .allMatches(info)
          .map((m) => HtmlText.strip(m.group(1)!))
          .toSet()
          .toList(),
      'chapters': int.tryParse(_chapterCount.firstMatch(info)?.group(1) ?? '') ?? 0,
      'synopsis': _group(_descText.firstMatch(html), multiline: true),
    };
  }

  // --------------------------------------------------------- Danh sách chương

  static final RegExp _listChapter = RegExp(
    r'<ul class="list-chapter[^"]*">(.*?)</ul>',
    dotAll: true,
  );
  static final RegExp _chapterLink = RegExp(
    r'<a[^>]*href="https://[^/]*/([a-z0-9-]+)/(\d+)/"[^>]*title="Chương (\d+)[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  List<JsonMap> chapters(String html) {
    final block = _listChapter.firstMatch(html);
    if (block == null) return const [];
    final out = <JsonMap>[];
    for (final m in _chapterLink.allMatches(block.group(1)!)) {
      out.add({
        'id': '${m.group(1)}/${m.group(2)}',
        'index': int.tryParse(m.group(3)!) ?? 0,
        'name': HtmlText.strip(m.group(4)!),
      });
    }
    return out;
  }

  // ---------------------------------------------------------- Nội dung chương

  /// Khối nội dung: giới hạn từ `id="chapter-c"` tới `id="chapter-append"` (đã
  /// loại khối điều hướng `.chapter-nav` nằm sau).
  static final RegExp _contentRegion = RegExp(
    r'id="chapter-c"[^>]*>(.*?)id="chapter-append"',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(
    r'<meta property="og:title"[^>]*content="([^"]*)"',
    caseSensitive: false,
  );
  static final RegExp _chapterNav = RegExp(
    r'id="(prev_chap|next_chap)"[^>]*href="([^"]*)"|'
    r'href="([^"]*)"[^>]*id="(prev_chap|next_chap)"',
  );

  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    final body = region?.group(1) ?? '';
    var prev = '', next = '';
    for (final m in _chapterNav.allMatches(html)) {
      final which = m.group(1) ?? m.group(4) ?? '';
      final href = m.group(2) ?? m.group(3) ?? '';
      if (which == 'prev_chap') prev = href;
      if (which == 'next_chap') next = href;
    }
    return {
      'id': id,
      'index':
          int.tryParse(RegExp(r'/(\d+)/$').firstMatch(id)?.group(1) ?? '') ??
          0,
      'name': _group(_chapterTitle.firstMatch(html)),
      'book_id': id.split('/').first,
      'prev_id': _navId(prev),
      'next_id': _navId(next),
      'paragraphs': HtmlText.paragraphs(
        // Bỏ quảng cáo chèn giữa bài (`class*=ads`).
        body.replaceAll(
          RegExp(r'<div[^>]*class="[^"]*ads[^"]*".*?</div>', dotAll: true),
          '',
        ),
      ),
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _tagNav = RegExp(
    r'href="https://[^/]*/tag/([a-z0-9-]+)/"[^>]*title="([^"]*)"',
  );

  /// Thể loại lấy từ menu "tag" trang chủ.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _tagNav.allMatches(html)) {
      final id = m.group(1)!;
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': HtmlText.strip(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích

  /// Tác giả có thể bọc `glyphicon` + khoảng trắng rồi mới tới link/tên.
  static String _authorName(String html) =>
      HtmlText.strip(html).replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _group(RegExpMatch? m, {bool multiline = false}) {
    if (m == null) return '';
    final raw = m.group(1) ?? '';
    return multiline ? HtmlText.paragraphs(raw).join('\n') : HtmlText.strip(raw);
  }

  /// `null` khi href rỗng hoặc `#` (nút điều hướng đã tắt ở trang cuối).
  static String? _navId(String? href) {
    if (href == null || href.isEmpty || href == '#') return null;
    return href;
  }
}
