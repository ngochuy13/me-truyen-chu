import '../../json.dart';
import '../../source/html_text.dart';

/// Cào các trang **danh sách** của aztruyen.top (trang chủ, thể loại, tìm
/// kiếm, tác giả) và danh mục thể loại ra `JsonMap`.
///
/// Mọi trang danh sách dùng chung thẻ `div.col-sm-12.col-md-6.story` (bìa,
/// tên, tác giả, lượt đọc / thích / số chương, mô tả ngắn). Id truyện là
/// `{slug}-{id}` — slug có thể chứa chữ Hán nên không giới hạn ở ASCII.
class AzTruyenListParser {
  const AzTruyenListParser();

  static const String _cardMarker = '<div class="col-sm-12 col-md-6 story">';

  /// Cột phải (lịch sử đọc, truyện ngẫu nhiên…) — cắt bỏ trước khi đọc thẻ.
  static final RegExp _sidebar = RegExp(r'<div class="[^"]*\bsidebar\b');

  static final RegExp _cardId = RegExp(
    r'href="https://aztruyen\.top/([^"/]+-\d+)/"',
  );
  static final RegExp _cardName = RegExp(
    r'<h2[^>]*>\s*<a[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _cardCover = RegExp(r'<img[^>]*?\ssrc="([^"]+)"');
  static final RegExp _cardCoverFull = RegExp(r'<img[^>]*?data-src="([^"]+)"');
  static final RegExp _cardAuthor = RegExp(
    r'href="https://aztruyen\.top/tac-gia/([^"/]+)/"[^>]*rel="author"[^>]*>'
    r'(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _cardDesc = RegExp(
    r'<p class="[^"]*\bdesc\b[^"]*">(.*?)</p>',
    dotAll: true,
  );

  /// Mục truyện trong **cột chính** của một trang danh sách.
  List<JsonMap> stories(String html) {
    final sidebar = _sidebar.firstMatch(html);
    final main = sidebar == null ? html : html.substring(0, sidebar.start);
    final blocks = main.split(_cardMarker).skip(1);
    return [
      for (final block in blocks) _story(block),
    ].where((s) => s.isNotEmpty).toList();
  }

  /// Thẻ của **một dải** trang chủ theo tiêu đề (vd "Truyện mới cập nhật") —
  /// trang chủ có hai dải liền nhau nên phải cắt đúng khúc.
  List<JsonMap> homeSection(String html, String title) {
    final start = html.indexOf('$title</div>');
    if (start < 0) return const [];
    final next = html.indexOf('row storylist', start);
    final section = html.substring(start, next < 0 ? html.length : next);
    return stories(section);
  }

  JsonMap _story(String block) {
    final id = _cardId.firstMatch(block)?.group(1);
    if (id == null) return const {};
    final name = group(_cardName.firstMatch(block));
    if (name.isEmpty) return const {};
    final author = _cardAuthor.firstMatch(block);
    final chapters = _meta(block, _partCount);
    return {
      'id': id,
      'slug': id,
      'name': name,
      'cover':
          _cardCoverFull.firstMatch(block)?.group(1) ??
          _cardCover.firstMatch(block)?.group(1) ??
          '',
      'author': author == null ? '' : HtmlText.strip(author.group(2)!),
      'author_id': author?.group(1) ?? '',
      // Nhãn `full-label` chỉ gắn cho truyện đã hoàn; thiếu nhãn thì không
      // khẳng định gì — để trống cho chi tiết lấp sau.
      'status': block.contains('class="full-label"') ? 'Hoàn thành' : '',
      'views': _meta(block, _readCount),
      'votes': _meta(block, _voteCount),
      'latest': chapters,
      'chapters': chapters,
      'synopsis': _synopsis(group(_cardDesc.firstMatch(block))),
    };
  }

  static final RegExp _readCount = _metaSpan('read-count');
  static final RegExp _voteCount = _metaSpan('vote-count');
  static final RegExp _partCount = _metaSpan('part-count');

  static RegExp _metaSpan(String cls) =>
      RegExp('<span class="$cls"[^>]*>(.*?)</span>', dotAll: true);

  /// Số trong `span.{cls}` — trước số là một icon `<svg>` nên bóc thẻ rồi đọc.
  static int _meta(String block, RegExp span) =>
      count(group(span.firstMatch(block)));

  /// Mô tả ngắn bị site cắt kèm dấu `…` ở cuối — bỏ cho gọn.
  static String _synopsis(String raw) =>
      raw.endsWith('…') ? raw.substring(0, raw.length - 1).trimRight() : raw;

  // ------------------------------------------------------------ Thể loại

  /// Link thể loại trong menu (có icon `<svg>` trước tên) / cột phải:
  /// `<a href="https://aztruyen.top/the-loai/{slug}/"…>[<svg>…</svg>] Tên</a>`.
  static final RegExp _catLink = RegExp(
    r'<a href="https://aztruyen\.top/the-loai/([a-z0-9-]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _catLink.allMatches(html)) {
      final name = HtmlText.strip(m.group(2)!);
      if (name.isEmpty) continue;
      seen.putIfAbsent(m.group(1)!, () => {'id': m.group(1)!, 'name': name});
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích dùng chung

  /// `503,450` / `1.006.970` -> số nguyên (site dùng dấu phẩy ngăn nghìn).
  static int count(String raw) =>
      int.tryParse(raw.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;

  /// Nhóm 1 của [m] đã bóc thẻ + giải mã thực thể; rỗng khi không khớp.
  static String group(RegExpMatch? m) =>
      m == null ? '' : HtmlText.strip(m.group(1) ?? '');
}
