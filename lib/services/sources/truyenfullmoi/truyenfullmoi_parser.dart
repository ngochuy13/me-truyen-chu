import '../../json.dart';
import '../../source/html_text.dart';
import 'truyenfullmoi_site.dart';

/// Cào HTML của **truyenfullmoi.net** (mã nguồn "truyenfull") ra `JsonMap`.
/// Gần giống parser của `truyenfull` nhưng lệch ở mấy điểm thì viết riêng:
/// - Link chương đặt `rel="nofollow"` **trước** `href` (`<a rel="nofollow"
///   href="…/chuong-{n}.html">`) — parser dùng chung cần `<a href` đứng đầu.
/// - Link tác giả có `rel="tag"` giữa `itemprop="author"` và `href`.
/// - Trang thể loại là `/truyen-{slug}/` (đã gom vào [TruyenFullMoiSite]).
/// - Nội dung chương dùng `<br>` (không phải `<p>`), có `div.ads` chèn giữa bài
///   và một mớ từ khoá spam cuối trang — phải lọc cả hai trước khi tách đoạn.
///
/// Mọi thứ cần lấy đều neo vào microdata schema.org (`itemprop="name"`,
/// `itemprop="author"`) và id `list-chapter` / `chapter-c` — ổn định hơn class
/// trình bày.
///
/// ⚠️ Trang lạ (soft 404) trả **HTTP 200 + trang chủ** hợp lệ nhưng trống dữ
/// liệu mình cần — mọi hàm trả rỗng, không ném lỗi.
class TruyenFullMoiParser {
  final TruyenFullMoiSite site;

  TruyenFullMoiParser(this.site)
    : _listItem = RegExp(
        '<h3 class="truyen-title"[^>]*>\\s*<a href="${site.baseUrl}'
        r'/([a-z0-9-]+(?:\.\d+)?)/"[^>]*>(.*?)</a>',
        dotAll: true,
      ),
      _chapterLink = RegExp(
        '<a[^>]*rel="nofollow"[^>]*href="${site.baseUrl}'
        r'/([a-z0-9-]+)/chuong-(\d+)'
        r'\.html"[^>]*title="([^"]*)"',
        dotAll: true,
      ),
      _navUrl = RegExp(
        '^${site.baseUrl}'
        r'/([a-z0-9-]+/chuong-\d+)\.html$',
      ),
      _authorLink = RegExp(
        '<a itemprop="author"[^>]*href="${site.baseUrl}/tac-gia/([a-z0-9-]+)/"',
      ),
      _categoryLink = RegExp(
        'href="${site.baseUrl}/truyen-([a-z-]+)/"[^>]*title="([^"]+?)"',
      );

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
  static final RegExp _author = RegExp(
    r'itemprop="author"[^>]*>(?:\s*<([a-z]+)[^>]*>\s*</\1>)*(.*?)</(?:span|a)>',
    dotAll: true,
  );
  static final RegExp _chapterCount = RegExp(r'([\d.,]+)\s*chương');
  static final RegExp _chapterNumber = RegExp(r'/chuong-(\d+)[/.]');
  static final RegExp _metaDescription = RegExp(
    r'<meta[^>]+name="description"[^>]+content="([^"]*)"',
    caseSensitive: false,
  );
  static final RegExp _genre = RegExp(
    r'itemprop="genre"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Danh sách truyện — trang danh sách, thể loại, tác giả và tìm kiếm dùng
  /// chung một khuôn mục.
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
      'id': id, // id = đúng path trang truyện
      'slug': _slugOf(id),
      'name': HtmlText.strip(head.group(2)!),
      'author': _authorName(block),
      'cover': _cover.firstMatch(block)?.group(1),
      'chapters': _number(_chapterCount.firstMatch(block)?.group(1)),
      'latest': _latestChapterNumber(block),
    };
  }

  /// Số chương lớn nhất trong các link `chuong-{n}` của một khối HTML.
  static int _latestChapterNumber(String html) {
    var max = 0;
    for (final m in _chapterNumber.allMatches(html)) {
      final n = int.parse(m.group(1)!);
      if (n > max) max = n;
    }
    return max;
  }

  /// Trang chi tiết truyện. [id] là path truyện app đang giữ.
  JsonMap story(String html, {required String id}) {
    final name = RegExp(
      r'<h1[^>]*class="title"[^>]*>(.*?)</h1>|<h1[^>]*>(.*?)</h1>',
      dotAll: true,
    ).firstMatch(html);
    if (name == null) return const {}; // soft 404 -> coi như không có truyện
    // Thể loại/trạng thái/tác giả lấy trong khối `.info` của truyện — quét cả
    // trang là dính menu + sidebar của cả chục truyện khác.
    final info =
        RegExp(
          r'<div class="info">(.*?)(?=<div class="rate|'
          r'<div class="desc|<div class="col-)',
          dotAll: true,
        ).firstMatch(html)?.group(1) ??
        '';
    return {
      'id': id,
      'slug': _slugOf(id),
      'name': HtmlText.strip(name.group(1) ?? name.group(2) ?? ''),
      'author': _authorName(info),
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
      'rating': _number(
        RegExp(
          r'itemprop="ratingValue"[^>]*>([^<]*)<',
        ).firstMatch(html)?.group(1),
      ),
      // Tổng số chương chỉ ở thẻ meta description (xem [_metaDescription]).
      'chapters': _number(
        _chapterCount
            .firstMatch(_metaDescription.firstMatch(html)?.group(1) ?? '')
            ?.group(1),
      ),
    };
  }

  /// Chương nằm trong `#list-chapter`; cắt đúng khối rồi mới quét.
  List<JsonMap> chapters(String html) {
    final block = RegExp(
      r'id="list-chapter".*?(?=<div class="col-truyen-side|<footer|$)',
      dotAll: true,
    ).firstMatch(html);
    if (block == null) return const [];
    final list = [
      for (final m in _chapterLink.allMatches(block.group(0)!))
        {
          'id': '${m.group(1)}/chuong-${m.group(2)}',
          'index': int.parse(m.group(2)!),
          'name': _chapterName(HtmlText.unescape(m.group(3)!)),
        },
    ]..sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
    return list;
  }

  /// Nội dung chương: khối `#chapter-c`. Đời thật chèn `div.ads` giữa bài và
  /// dính mớ từ khoá spam into cuối trang — gỡ cả hai rồi mới tách đoạn theo
  /// `<br>`.
  JsonMap chapterContent(String html, {required String id}) {
    final raw = RegExp(
      r'<div[^>]+id="chapter-c"[^>]*>(.*?)</div>\s*(?:<div|</div>)',
      dotAll: true,
    ).firstMatch(html)?.group(1);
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
      'next_id': _navId(html, 'next_chap'),
      'prev_id': _navId(html, 'prev_chap'),
      'paragraphs': raw == null
          ? const <String>[]
          : _withoutTitleLine(HtmlText.paragraphs(_sanitize(raw)), name),
    };
  }

  /// Gỡ khối quảng cáo `div.ads` (chèn giữa bài) và mớ từ khoá spam cuối cùng
  /// (mấy dòng "truyenfull, truyenfullvn, …" chạy trước `</div>` đóng) — cả hai
  /// là nhồi từ khoá của site, không phải nội dung truyện.
  ///
  /// Spam luôn mang chuỗi `truy…full` lặp liên tiếp (tên miền site), thứ mà lời
  /// văn truyện thật không bao giờ chứa — cắt từ dấu xuống dòng cuối trước cụm
  /// đó là an toàn.
  static String _sanitize(String raw) {
    var s = raw.replaceAll(
      RegExp(r'<div[^>]*class="[^"]*ads[^"]*".*?</div>', dotAll: true),
      '',
    );
    final spam = RegExp(r'truy\w*full', caseSensitive: false).firstMatch(s);
    if (spam == null) return s;
    final breakBefore = s.lastIndexOf('<br', spam.start);
    return breakBefore < 0 ? s : s.substring(0, breakBefore);
  }

  /// Thể loại lấy từ menu "Thể loại" trên trang chủ.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _categoryLink.allMatches(html)) {
      final id = m.group(1)!;
      // Trang danh sách (`truyen-moi-cap-nhat`, `truyen-hot`, `truyen-full`)
      // cũng khớp khuôn link này — so với path đầy đủ `truyen-{id}`; kèm
      // `truyen-khac` (không phải thể loại thật).
      if (site.lists.values.contains('truyen-$id') ||
          id == 'full' ||
          id == 'khac') {
        continue;
      }
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': _categoryName(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  static String _categoryName(String title) => HtmlText.unescape(title)
      .replaceFirst(RegExp(r'^Truyện\s+'), '')
      .replaceFirst(RegExp(r'\s*(?:hay miễn phí)?$'), '')
      .trim();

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

  /// Id truyện có kèm số (`ten-truyen.19329`), URL chương thì không.
  static String _slugOf(String id) => id.split('.').first;

  static String _chapterName(String title) {
    final i = title.indexOf(RegExp(r'[-–]\s*Chương\s'));
    return (i < 0 ? title : title.substring(i + 1))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Dòng đầu của nội dung lặp lại đúng tên chương -> bỏ, trình đọc đã hiện tên
  /// chương ở đầu trang.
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

  /// "2.043" / "2,043" đều là 2043; "0.0" (điểm) giữ nguyên phần thập phân.
  static num _number(String? raw) {
    if (raw == null) return 0;
    final cleaned = raw.replaceAll(RegExp(r'[.,](?=\d{3}\b)'), '');
    return num.tryParse(cleaned) ?? 0;
  }
}
