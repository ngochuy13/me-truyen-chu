import '../../json.dart';
import '../../source/html_text.dart';
import 'truyenfull_site.dart';

/// Cào HTML của các site chạy mã nguồn **truyenfull** (`truyenhoan.com`,
/// `truyenfull.live`) ra `JsonMap` để mapper dùng chung một đường với các nguồn
/// có API.
///
/// Trang dùng microdata schema.org nên mọi thứ cần lấy đều có mốc neo ổn định
/// (`itemprop="name"`, `itemprop="author"`, `id="list-chapter"`) — bám vào đó
/// chứ đừng bám class trình bày, class đổi theo giao diện.
///
/// ⚠️ Site trả **HTTP 200 + trang chủ** cho URL không tồn tại (soft 404), nên
/// mọi hàm ở đây phải chịu được "HTML hợp lệ nhưng không có dữ liệu mình cần"
/// -> trả rỗng thay vì ném lỗi.
class TruyenFullParser {
  final TruyenFullSite site;

  TruyenFullParser(this.site)
    : _listItem = RegExp(
        '<h3 class="truyen-title"[^>]*>\\s*<a[^>]*href="${site.baseUrl}'
        r'/([a-z0-9-]+(?:\.\d+)?)/"[^>]*>(.*?)</a>',
        dotAll: true,
      ),
      _chapterLink = RegExp(
        '<a[^>]*href="${site.baseUrl}'
        r'/([a-z0-9-]+)/chuong-(\d+)'
        '${_escape(site.chapterSuffix)}"[^>]*title="([^"]*)"',
      ),
      _navUrl = RegExp(
        '^${site.baseUrl}'
        r'/([a-z0-9-]+/chuong-\d+)'
        '${_escape(site.chapterSuffix)}\$',
      ),
      _authorLink = RegExp(
        '<a[^>]*itemprop="author"[^>]*href="${site.baseUrl}/tac-gia/([a-z0-9-]+)/"',
      ),
      _categoryLink = RegExp(
        'href="${site.baseUrl}/${site.genrePrefix}([a-z0-9-]+)${site.genreSuffix}/"'
        '[^>]*title="([^"]+?)"',
      );

  /// Mục danh sách: link truyện `/{slug}/` hoặc `/{slug}.{số}/` (tuỳ site).
  final RegExp _listItem;
  final RegExp _chapterLink;
  final RegExp _navUrl;
  final RegExp _authorLink;
  final RegExp _categoryLink;

  /// Khối bọc mỗi mục trong danh sách (bìa lazy-load, tác giả, số chương).
  static final RegExp _listBlock = RegExp(
    r'<div class="row"[^>]*itemtype="https://schema\.org/Book".*?'
    r'(?=<div class="row"[^>]*itemtype="https://schema\.org/Book"|$)',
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
  static final RegExp _chapterNumber = RegExp(r'/chuong-(\d+)[/.]');

  /// Tổng số chương của trang truyện chỉ ghi ở **thẻ meta description**
  /// ("…số độ dài 2043 chương…"). Trong thân trang, chuỗi "N chương" là menu
  /// lọc ("Dưới 100 chương", "100 - 500 chương") — quét bừa là ra số của người
  /// khác, rồi danh sách chương dừng sớm ngay giữa truyện.
  static final RegExp _metaDescription = RegExp(
    r'<meta[^>]+name="description"[^>]+content="([^"]*)"',
    caseSensitive: false,
  );
  static final RegExp _genre = RegExp(
    r'itemprop="genre"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Danh sách truyện của trang list, trang thể loại, trang tác giả và trang
  /// tìm kiếm — bốn trang dùng **chung một khuôn** mục.
  List<JsonMap> stories(String html) => _listBlock
      .allMatches(html)
      .map((m) => _storyFromBlock(m.group(0)!))
      .where((e) => e.isNotEmpty)
      .toList();

  JsonMap _storyFromBlock(String block) {
    final head = _listItem.firstMatch(block);
    if (head == null) return const {};
    final id = head.group(1)!;
    return {
      'id': id, // id = đúng path của trang truyện
      'slug': _slugOf(id),
      'name': HtmlText.strip(head.group(2)!),
      'author': _authorName(block),
      'cover': _cover.firstMatch(block)?.group(1),
      // Có site ghi "2.043 chương" ngay trong mục, site kia chỉ để link tới
      // chương mới nhất -> lấy được cái nào dùng cái đó.
      'chapters': _number(_chapterCount.firstMatch(block)?.group(1)),
      'latest': _latestChapterNumber(block),
    };
  }

  /// Số chương lớn nhất trong các link `chuong-{n}` của một khối HTML.
  static int _latestChapterNumber(String html) {
    var max = 0;
    for (final m in _chapterNumber.allMatches(html)) {
      final n = int.tryParse(m.group(1) ?? '') ?? 0;
      if (n > max) max = n;
    }
    return max;
  }

  /// Trang chi tiết truyện. [id] là path truyện app đang giữ.
  JsonMap story(String html, {required String id}) {
    // Tên nằm trong tiêu đề có `class="title"` (`.hoan`/`.live`: `<h1>`,
    // `.win`: `<h3>`). Chỉ khi hết tìm thấy mới rơi về `<h1>` chung chung — vì
    // `.win` có `<h1><a class="header-logo">` ở đầu trang, quét `<h1>` trước là
    // dính logo thay vì tên truyện.
    final name =
        RegExp(
          r'<h[13][^>]*class="title"[^>]*>(.*?)</h[13]>',
          dotAll: true,
        ).firstMatch(html) ??
        RegExp(r'<h1[^>]*>(.*?)</h1>', dotAll: true).firstMatch(html);
    if (name == null) return const {}; // soft 404 -> coi như không có truyện
    // Thể loại/trạng thái phải lấy trong khối `.info` của truyện: cả trang còn
    // có menu + sidebar cũng gắn `itemprop="genre"`, quét cả trang là dính cả
    // chục thể loại của người khác.
    final info =
        RegExp(
          r'<div class="info">(.*?)(?=<div class="rate|<div class="desc|<div class="col-)',
          dotAll: true,
        ).firstMatch(html)?.group(1) ??
        '';
    return {
      'id': id,
      'slug': _slugOf(id),
      'name': HtmlText.strip(name.group(1) ?? name.group(2) ?? ''),
      'author': _authorName(info),
      // Trang tác giả (`/tac-gia/{slug}/`) chính là dải "Cùng tác giả".
      'author_id': _authorLink.firstMatch(html)?.group(1) ?? '',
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
      // Có site bỏ hẳn khối đánh giá -> `0`, thẻ truyện tự ẩn sao.
      'rating': _number(
        RegExp(
          r'itemprop="ratingValue"[^>]*>([^<]*)<',
        ).firstMatch(html)?.group(1),
      ),
      // Tổng số chương: chỉ tin thẻ meta (xem [_metaDescription]). Không có thì
      // để 0 = "chưa biết" -> trang chi tiết cứ tải tiếp tới khi hết chương.
      'chapters': _number(
        _chapterCount
            .firstMatch(_metaDescription.firstMatch(html)?.group(1) ?? '')
            ?.group(1),
      ),
    };
  }

  /// Chương nằm trong `#list-chapter`; ngoài khối đó còn có mục "chương mới
  /// nhất" của **truyện khác** -> cắt đúng khối rồi mới quét.
  List<JsonMap> chapters(String html) {
    final block = RegExp(
      r'id="list-chapter".*?(?=<div class="col-truyen-side|<footer|$)',
      dotAll: true,
    ).firstMatch(html);
    if (block == null) return const [];
    return [
      for (final m in _chapterLink.allMatches(block.group(0)!))
        {
          'id': '${m.group(1)}/chuong-${m.group(2)}',
          'index': int.tryParse(m.group(2) ?? '') ?? 0,
          'name': _chapterName(HtmlText.unescape(m.group(3)!)),
        },
    ];
  }

  /// Nội dung chương: `#chapter-c`, đã bỏ khối quảng cáo chèn giữa bài.
  JsonMap chapterContent(String html, {required String id}) {
    final body = RegExp(
      r'<div[^>]+id="chapter-c"[^>]*>(.*?)</div>\s*(?:<div|</div>)',
      dotAll: true,
    ).firstMatch(html);
    final title = RegExp(
      r'<a class="chapter-title"[^>]*>(.*?)</a>'
      r'|<h2><span class="chapter-text">(.*?)</span>(.*?)</h2>',
      dotAll: true,
    ).firstMatch(html);
    final name = title == null
        ? ''
        : HtmlText.strip(
            '${title.group(1) ?? ''}${title.group(2) ?? ''}'
            '${title.group(3) ?? ''}',
          );
    return {
      'id': id,
      'index':
          int.tryParse(
            RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '',
          ) ??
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
                body
                    .group(1)!
                    .replaceAll(
                      RegExp(
                        r'<div[^>]*class="[^"]*ads[^"]*".*?</div>',
                        dotAll: true,
                      ),
                      '',
                    ),
              ),
              name,
            ).where((p) => !_isPromoLine(p)).toList(),
    };
  }

  /// Thể loại lấy từ menu "Thể loại" của trang chủ — site không có endpoint nào
  /// liệt kê, và hardcode thì lệch ngay khi họ thêm mục.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _categoryLink.allMatches(html)) {
      final id = m.group(1)!;
      // Trang danh sách (`truyen-moi-cap-nhat`…) cũng khớp khuôn link này.
      if (site.lists.containsValue(id)) continue;
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': _categoryName(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  /// `title="Truyện Tiên Hiệp hoàn"` -> `Tiên Hiệp`.
  static String _categoryName(String title) => HtmlText.unescape(title)
      .replaceFirst(RegExp(r'^Truyện\s+'), '')
      .replaceFirst(RegExp(r'\s+hoàn$', caseSensitive: false), '')
      .trim();

  /// Id chương của nút `next_chap`/`prev_chap` — `null` khi đã hết chương
  /// (href lúc đó là `javascript:void(0)`).
  String? _navId(String html, String anchorId) {
    final anchor = RegExp(
      'id="$anchorId"[^>]*href="([^"]*)"|href="([^"]*)"[^>]*id="$anchorId"',
    ).firstMatch(html);
    return _navUrl
        .firstMatch(anchor?.group(1) ?? anchor?.group(2) ?? '')
        ?.group(1);
  }

  String _authorName(String html) {
    final m = _author.firstMatch(html);
    return m == null ? '' : HtmlText.strip(m.group(2) ?? '');
  }

  /// Id truyện có site kèm số (`ten-truyen.19329`), URL chương thì không.
  static String _slugOf(String id) => id.split('.').first;

  /// `title` là "Tên truyện - Chương 1: Tiêu đề" -> chỉ giữ phần chương.
  static String _chapterName(String title) {
    final i = title.indexOf(RegExp(r'[-–]\s*Chương\s'));
    return (i < 0 ? title : title.substring(i + 1))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Dòng đầu của nội dung lặp lại đúng tên chương -> bỏ, vì trình đọc đã hiện
  /// tên chương ở đầu trang rồi.
  static List<String> _withoutTitleLine(List<String> paragraphs, String name) {
    if (paragraphs.isEmpty || name.isEmpty) return paragraphs;
    final first = paragraphs.first.replaceAll(RegExp(r'\s+'), ' ').trim();
    return first == name ? paragraphs.sublist(1) : paragraphs;
  }

  static String _group(RegExpMatch? m, {bool multiline = false}) {
    if (m == null) return '';
    final raw = m.group(1) ?? '';
    return multiline
        ? HtmlText.paragraphs(raw).join('\n')
        : HtmlText.strip(raw);
  }

  /// Dòng quảng cáo "đọc truyện miễn phí tại {site}" đầu bài của một số clone
  /// (`.win`) — thường đứng riêng trong cặp `[...]`, gạch cho sạch.
  static bool _isPromoLine(String p) =>
      p.startsWith('[') && p.contains('truyện miễn phí tại');

  /// "2.043" / "2,043" đều là 2043; "0.0" (điểm) giữ nguyên phần thập phân.
  static num _number(String? raw) {
    if (raw == null) return 0;
    final cleaned = raw.replaceAll(RegExp(r'[.,](?=\d{3}\b)'), '');
    return num.tryParse(cleaned) ?? 0;
  }

  /// Đuôi URL (`.html`, `/`) đi thẳng vào biểu thức chính quy -> phải thoát.
  static String _escape(String s) => RegExp.escape(s);
}
