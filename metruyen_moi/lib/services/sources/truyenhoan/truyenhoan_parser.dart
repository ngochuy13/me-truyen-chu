import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của `truyenhoan.com` (bản kế nhiệm `truyenfull.tv`) ra `JsonMap`
/// để mapper dùng chung một đường với các nguồn API khác.
///
/// Trang dùng microdata schema.org nên mọi thứ cần lấy đều có mốc neo ổn định
/// (`itemprop="name"`, `itemprop="author"`, `id="list-chapter"`) — bám vào đó
/// chứ đừng bám class trình bày, class đổi theo giao diện.
///
/// ⚠️ Site trả **HTTP 200 + trang chủ** cho URL không tồn tại (soft 404), nên
/// mọi hàm ở đây phải chịu được "HTML hợp lệ nhưng không có dữ liệu mình cần"
/// -> trả rỗng thay vì ném lỗi.
class TruyenHoanParser {
  TruyenHoanParser._();

  static const String _host = 'https://truyenhoan.com';

  /// Một mục trong danh sách/tìm kiếm: link truyện `/{slug}.{id}/` + tên.
  static final RegExp _listItem = RegExp(
    r'<h3 class="truyen-title"[^>]*>\s*<a href="' +
        _host +
        r'/([a-z0-9-]+)\.(\d+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Khối thông tin đi kèm mỗi mục (bìa lazy-load, tác giả, số chương).
  static final RegExp _listBlock = RegExp(
    r'<div class="row"[^>]*itemtype="https://schema\.org/Book".*?(?=<div class="row"[^>]*itemtype="https://schema\.org/Book"|$)',
    dotAll: true,
  );

  static final RegExp _cover = RegExp(r'data-desk-image="([^"]+)"');

  /// Tên tác giả nằm sau `itemprop="author"` ở **hai khuôn khác nhau**:
  /// `<a itemprop="author" href=…>Tên</a>` (trang truyện) và
  /// `<span itemprop="author"><span class="glyphicon"></span> Tên</span>`
  /// (danh sách) — nuốt cặp thẻ rỗng dẫn đầu, nếu không chỉ bắt được thẻ icon.
  static final RegExp _author = RegExp(
    r'itemprop="author"[^>]*>(?:\s*<([a-z]+)[^>]*>\s*</\1>)*(.*?)</(?:span|a)>',
    dotAll: true,
  );
  static final RegExp _chapterCount = RegExp(r'([\d.,]+)\s*chương');
  static final RegExp _genre = RegExp(
    r'itemprop="genre"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Danh sách truyện của trang list, trang thể loại, trang tác giả và trang
  /// tìm kiếm — bốn trang dùng **chung một khuôn** mục.
  static List<JsonMap> stories(String html) => _listBlock
      .allMatches(html)
      .map((m) => _storyFromBlock(m.group(0)!))
      .where((e) => e.isNotEmpty)
      .toList();

  static JsonMap _storyFromBlock(String block) {
    final head = _listItem.firstMatch(block);
    if (head == null) return const {};
    final slug = head.group(1)!;
    return {
      'id': '$slug.${head.group(2)}', // id = đúng path của trang truyện
      'slug': slug,
      'name': HtmlText.strip(head.group(3)!),
      'author': _authorName(block),
      'cover': _cover.firstMatch(block)?.group(1),
      'chapters': _number(_chapterCount.firstMatch(block)?.group(1)),
    };
  }

  static String _authorName(String html) {
    final m = _author.firstMatch(html);
    return m == null ? '' : HtmlText.strip(m.group(2) ?? '');
  }

  /// Trang chi tiết truyện. [id] là `{slug}.{số}` mà app đang giữ.
  static JsonMap story(String html, {required String id}) {
    final name = RegExp(
      r'<h1 class="title"[^>]*>(.*?)</h1>',
      dotAll: true,
    ).firstMatch(html);
    if (name == null) return const {}; // soft 404 -> coi như không có truyện
    // Thể loại/trạng thái phải lấy trong khối `.info` của truyện: cả trang còn
    // có menu + sidebar cũng gắn `itemprop="genre"`, quét cả trang là dính 14
    // thể loại của người khác.
    final info = RegExp(
      r'<div class="info">(.*?)(?=<div class="rate|<div class="desc|<div class="col-)',
      dotAll: true,
    ).firstMatch(html)?.group(1) ?? '';
    final authorLink = RegExp(
      r'<a itemprop="author" href="' + _host + r'/tac-gia/([a-z0-9-]+)/"',
    ).firstMatch(html);
    return {
      'id': id,
      'slug': id.split('.').first,
      'name': HtmlText.strip(name.group(1)!),
      'author': _authorName(info),
      // Trang tác giả (`/tac-gia/{slug}/`) chính là dải "Cùng tác giả".
      'author_id': authorLink?.group(1) ?? '',
      'cover': RegExp(
        r'<img[^>]+src="([^"]+)"[^>]*itemprop="image"',
      ).firstMatch(html)?.group(1),
      'status': _group(
        RegExp(
          r'Trạng thái:</h3>\s*<span[^>]*>(.*?)</span>',
          dotAll: true,
        ).firstMatch(info),
      ),
      'synopsis': _group(
        RegExp(
          r'<div class="desc-text[^"]*"[^>]*>(.*?)</div>',
          dotAll: true,
        ).firstMatch(html),
        multiline: true,
      ),
      'genres': _genre
          .allMatches(info)
          .map((m) => HtmlText.strip(m.group(1)!))
          .toSet()
          .toList(),
      'rating': _number(
        RegExp(r'itemprop="ratingValue"[^>]*>([^<]*)<').firstMatch(html)?.group(1),
      ),
      'chapters': _number(_chapterCount.firstMatch(html)?.group(1)),
    };
  }

  /// Chương nằm trong `#list-chapter`; ngoài khối đó còn có mục "chương mới
  /// nhất" của **truyện khác** -> cắt đúng khối rồi mới quét.
  static List<JsonMap> chapters(String html) {
    final block = RegExp(
      r'id="list-chapter".*?(?=<div class="col-truyen-side|<footer|$)',
      dotAll: true,
    ).firstMatch(html);
    if (block == null) return const [];
    final link = RegExp(
      r'<a href="' +
          _host +
          r'/([a-z0-9-]+)/chuong-(\d+)\.html"[^>]*title="([^"]*)"',
    );
    return [
      for (final m in link.allMatches(block.group(0)!))
        {
          'id': '${m.group(1)}/chuong-${m.group(2)}',
          'index': int.parse(m.group(2)!),
          'name': _chapterName(HtmlText.unescape(m.group(3)!)),
        },
    ];
  }

  /// `title` là "Tên truyện - Chương 1: Tiêu đề" -> chỉ giữ phần chương.
  static String _chapterName(String title) {
    final i = title.indexOf(RegExp(r'[-–]\s*Chương\s'));
    return (i < 0 ? title : title.substring(i + 1))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Nội dung chương: `#chapter-c`, đã bỏ khối quảng cáo chèn giữa bài.
  static JsonMap chapterContent(String html, {required String id}) {
    final body = RegExp(
      r'<div[^>]+id="chapter-c"[^>]*>(.*?)</div>\s*(?:<div|</div>)',
      dotAll: true,
    ).firstMatch(html);
    final title = RegExp(
      r'<a class="chapter-title"[^>]*>(.*?)</a>|<h2><span class="chapter-text">(.*?)</span>(.*?)</h2>',
      dotAll: true,
    ).firstMatch(html);
    final name = title == null
        ? ''
        : HtmlText.strip(
            '${title.group(1) ?? ''}${title.group(2) ?? ''}${title.group(3) ?? ''}',
          );
    return {
      'id': id,
      'index':
          int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ??
          0,
      'name': name,
      // Nút điều hướng của trang: hết chương thì href là `javascript:void(0)`.
      'next_id': _navId(html, 'next_chap'),
      'prev_id': _navId(html, 'prev_chap'),
      'paragraphs': body == null
          ? const <String>[]
          // Quảng cáo trong bài nằm trong `<div class="ads...">` -> bỏ trước.
          : _withoutTitleLine(
              HtmlText.paragraphs(
                body.group(1)!.replaceAll(
                  RegExp(
                    r'<div[^>]*class="[^"]*ads[^"]*".*?</div>',
                    dotAll: true,
                  ),
                  '',
                ),
              ),
              name,
            ),
    };
  }

  /// Id chương của nút `next_chap`/`prev_chap` — `null` khi đã hết chương
  /// (href lúc đó là `javascript:void(0)`).
  static String? _navId(String html, String anchorId) {
    final anchor = RegExp(
      'id="$anchorId"[^>]*href="([^"]*)"|href="([^"]*)"[^>]*id="$anchorId"',
    ).firstMatch(html);
    final url = anchor?.group(1) ?? anchor?.group(2) ?? '';
    return RegExp(
      '^$_host' r'/([a-z0-9-]+/chuong-\d+)\.html$',
    ).firstMatch(url)?.group(1);
  }

  /// Dòng đầu của nội dung lặp lại đúng tên chương -> bỏ, vì trình đọc đã hiện
  /// tên chương ở đầu trang rồi.
  static List<String> _withoutTitleLine(List<String> paragraphs, String name) {
    if (paragraphs.isEmpty || name.isEmpty) return paragraphs;
    final first = paragraphs.first.replaceAll(RegExp(r'\s+'), ' ').trim();
    return first == name ? paragraphs.sublist(1) : paragraphs;
  }

  /// Thể loại lấy từ menu "Thể loại" của trang chủ (link `/truyen-x/hoan/`) —
  /// site không có API nào liệt kê, và hardcode thì lệch ngay khi họ thêm mục.
  static List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    final link = RegExp(
      'href="$_host/(truyen-[a-z0-9-]+)/hoan/"[^>]*title="Truyện ([^"]+?) hoàn"',
    );
    for (final m in link.allMatches(html)) {
      seen.putIfAbsent(
        m.group(1)!,
        () => {'id': m.group(1)!, 'name': HtmlText.unescape(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  static String _group(RegExpMatch? m, {bool multiline = false}) {
    if (m == null) return '';
    final raw = m.group(1) ?? '';
    return multiline ? HtmlText.paragraphs(raw).join('\n') : HtmlText.strip(raw);
  }

  /// "2.043" / "2,043" đều là 2043; "0.0" (điểm) giữ nguyên phần thập phân.
  static num _number(String? raw) {
    if (raw == null) return 0;
    final cleaned = raw.replaceAll(RegExp(r'[.,](?=\d{3}\b)'), '');
    return num.tryParse(cleaned) ?? 0;
  }
}
