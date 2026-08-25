import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **MetruyenHotVN** (`metruyenhotvn.com`) ra `JsonMap`.
///
/// Site Laravel với theme tự chế; id truyện/chương là đường dẫn:
/// - Danh sách dạng bảng: `<tr>` với ảnh `td.image img[data-src]`, tên
///   `h3.rv-home-a-title a`, trạng thái `Trạng thái: X`, tác giả
///   `<span itemprop=author>`, thể loại `<a itemprop=genre>`, chương mới
///   `td.chap a (/{slug}/chuong-{n}/)`.
/// - Danh sách dạng lưới (trang chủ / tìm kiếm): `div.book-item` với tên
///   `h3.name-book`, ảnh `img[data-src]`, số chương `.chap`.
/// - Chi tiết: `<h1 class=title>` (có thể bọc `<a>`), tác giả
///   `<span itemprop="author">`, thể loại `<span itemprop=genre>`, trạng thái
///   `<span class=status>`, mô tả sau nhãn "Thông tin chi tiết:".
/// - Danh sách chương: chuỗi `option` trong HTML trả về từ
///   `ajax/list-chapter`, id `/{slug}/chuong-{n}/`.
/// - Nội dung chương: khối `div.book-list.full-story.content.chapter-c` với
///   `<p>` chứa entity HTML (`&ldquo;`, `&aacute;`...) — dùng `HtmlText.unescape`.
class MetruyenHotVNParser {
  const MetruyenHotVNParser();

  // ---------------------------------------------------- Danh sách (lưới)

  static final RegExp _gridItem = RegExp(
    r'<div class="col-xs-4 col-md-2 ?(full)?">(.*?)(?=<div class="col-xs-4 col-md-2|</div>\s*</div>)',
    dotAll: true,
  );
  static final RegExp _gridLink = RegExp(
    r'<a href="/([a-z0-9-]+)/"[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _gridName = RegExp(
    r'<div class=name-book>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _gridImg = RegExp(
    r'<img[^>]*data-src="([^"]+)"',
    dotAll: true,
  );

  /// Thẻ truyện kiểu lưới (trang chủ / kết quả tìm kiếm).
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    for (final m in _gridItem.allMatches(html)) {
      final block = m.group(2)!;
      final link = _gridLink.firstMatch(block);
      if (link == null) continue;
      final name = HtmlText.unescape(
        _gridName.firstMatch(block)?.group(1) ?? link.group(2)!,
      );
      final slug = link.group(1)!;
      if (name.trim().isEmpty) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': name.trim(),
        'author': '', // lưới không kèm tác giả rõ ràng — chi tiết mới có
        'status': m.group(1) == 'full' ? 'Hoàn thành' : '',
        'cover': _gridImg.firstMatch(block)?.group(1) ?? '',
      });
    }
    return out;
  }

  // ---------------------------------------------------- Danh sách (bảng)

  static final RegExp _row = RegExp(r'<tr>(.*?)</tr>', dotAll: true);
  static final RegExp _rowImg = RegExp(
    r'<td class="image[^"]*"><a href="/([a-z0-9-]+)/"[^>]*title="([^"]*)".*?<img[^>]*data-src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _rowName = RegExp(
    r'<h3 class=rv-home-a-title[^>]*>\s*<a[^>]*title="([^"]*)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _rowStatus = RegExp(
    r'Trạng thái:\s*(.*?)</p>',
    dotAll: true,
  );
  static final RegExp _rowAuthor = RegExp(
    r'Tác giả:\s*<span[^>]*>(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _rowGenre = RegExp(
    r'<a itemprop=genre[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _rowChapNum = RegExp(r'chuong-(\d+)');

  /// Thẻ truyện kiểu bảng (danh-sach / the-loai).
  List<JsonMap> rows(String html) {
    final out = <JsonMap>[];
    for (final r in _row.allMatches(html)) {
      final block = r.group(1)!;
      final img = _rowImg.firstMatch(block);
      if (img == null) continue; // hàng không phải truyện (vd: header)
      final slug = img.group(1)!;
      final nameMatch = _rowName.firstMatch(block);
      final name = HtmlText.unescape(nameMatch?.group(2) ?? img.group(2)!);
      if (name.trim().isEmpty) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': name.trim(),
        'author': HtmlText.unescape(
          _rowAuthor.firstMatch(block)?.group(1) ?? '',
        ),
        'status':
            _rowStatus
                .firstMatch(block)
                ?.group(1)
                ?.replaceAll(RegExp(r'<[^>]+>'), '')
                .trim() ??
            '',
        'genres': [
          for (final g in _rowGenre.allMatches(block))
            HtmlText.unescape(g.group(1)!).trim(),
        ]..removeWhere((x) => x.isEmpty),
        'cover': img.group(3),
        'latest': _rowLatest(block),
      });
    }
    return out;
  }

  int _rowLatest(String block) {
    final m = _rowChapNum.firstMatch(block);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1 class=title[^>]*>\s*(?:<a[^>]*>)?(.*?)(?:</a>)?</h1>',
    dotAll: true,
  );
  static final RegExp _detailPoster = RegExp(r'data-src="(https://img[^"]+)"');
  static final RegExp _detailAuthor = RegExp(
    r'itemprop="?author"?[^>]*>\s*([^<]+)',
    dotAll: true,
  );
  static final RegExp _detailStatus = RegExp(
    r'Trạng thái:\s*<span class=status>([^<]*)',
    dotAll: true,
  );
  static final RegExp _detailGenre = RegExp(
    r'<span itemprop=genre[^>]*title="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _detailSynopsis = RegExp(
    r'Thông tin chi tiết:</p>\s*(.*?)\s*</div>',
    dotAll: true,
  );

  /// Chi tiết truyện — trả chuỗi giống `detailJsonMap` để mapper dùng chung.
  JsonMap story(String html, {required String id}) => {
    'id': id,
    'slug': id,
    'name': HtmlText.unescape(
      _detailTitle.firstMatch(html)?.group(1) ?? '',
    ).replaceAll(RegExp(r'<[^>]+>'), '').trim(),
    'author': HtmlText.unescape(
      _detailAuthor.firstMatch(html)?.group(1) ?? '',
    ).trim(),
    'status': (_detailStatus.firstMatch(html)?.group(1) ?? '').trim(),
    'genres': [for (final m in _detailGenre.allMatches(html)) m.group(1)!]
      ..removeWhere((x) => x.isEmpty),
    'cover': _detailPoster.firstMatch(html)?.group(1) ?? '',
    'synopsis': HtmlText.unescape(
      HtmlText.paragraphs(
        _detailSynopsis.firstMatch(html)?.group(1) ?? '',
      ).join('\n'),
    ).trim(),
  };

  // ------------------------------------------------- Danh sách chương (AJAX)

  static final RegExp _chapterOption = RegExp(
    r'value="/([a-z0-9-]+)/chuong-(\d+)/"',
  );

  /// Danh sách chương từ HTML `<select>` của `ajax/list-chapter`.
  /// Trả theo thứ tự ascending (site đã sắp).
  List<JsonMap> chapters(String html, {required String storyId}) => [
    for (final m in _chapterOption.allMatches(html))
      {
        'id': '$storyId/chuong-${m.group(2)}',
        'name': 'Chương ${m.group(2)}',
        'index': int.tryParse(m.group(2)!) ?? 0,
      },
  ];

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div class="book-list full-story content chapter-c"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) => {
    'id': id,
    'name': 'Chương ${_chapterIndex(id)}',
    'index': _chapterIndex(id),
    'paragraphs': [
      for (final p in HtmlText.paragraphs(
        _contentBox.firstMatch(html)?.group(1) ?? '',
      ))
        _vnNamed(p),
    ],
  };

  // ------------------------------------------------------------ Thể loại

  static final RegExp _navGenre = RegExp(
    r'href="(/the-loai/([a-z0-9-]+)/)"[^>]*title="([^"]+)"',
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _navGenre.allMatches(html))
        if (seen.add(m.group(2)!))
          {'id': m.group(2), 'slug': m.group(2), 'name': m.group(3)!.trim()},
    ];
  }

  // ------------------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) {
    final m = RegExp(r'chuong-(\d+)').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  // Site đẻ nội dung bằng thực thể có tên tiếng Việt (`&igrave;`, `&ldquo;`)
  // mà HtmlText.unescape (dùng chung) không dịch — bổ sung riêng cho nguồn.
  static final Map<String, String> _named = {
    '&agrave;': 'à',
    '&aacute;': 'á',
    '&acirc;': 'â',
    '&atilde;': 'ã',
    '&auml;': 'ä',
    '&egrave;': 'è',
    '&eacute;': 'é',
    '&ecirc;': 'ê',
    '&igrave;': 'ì',
    '&iacute;': 'í',
    '&ograve;': 'ò',
    '&oacute;': 'ó',
    '&ocirc;': 'ô',
    '&otilde;': 'õ',
    '&ugrave;': 'ù',
    '&uacute;': 'ú',
    '&uuml;': 'ü',
    '&yacute;': 'ý',
    '&Agrave;': 'À',
    '&Aacute;': 'Á',
    '&Acirc;': 'Â',
    '&Atilde;': 'Ã',
    '&Egrave;': 'È',
    '&Eacute;': 'É',
    '&Ecirc;': 'Ê',
    '&Igrave;': 'Ì',
    '&Iacute;': 'Í',
    '&Ograve;': 'Ò',
    '&Oacute;': 'Ó',
    '&Ocirc;': 'Ô',
    '&Otilde;': 'Õ',
    '&Ugrave;': 'Ù',
    '&Uacute;': 'Ú',
    '&Uuml;': 'Ü',
    '&Yacute;': 'Ý',
    '&Aring;': 'Å',
    '&ldquo;': '“',
    '&rdquo;': '”',
    '&lsquo;': '‘',
    '&rsquo;': '’',
    '&hellip;': '…',
    '&mdash;': '—',
    '&ndash;': '–',
  };

  static String _vnNamed(String s) {
    var out = s;
    for (final e in _named.entries) {
      out = out.replaceAll(e.key, e.value);
    }
    return out;
  }
}
