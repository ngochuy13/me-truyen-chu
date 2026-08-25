import 'dart:convert';

import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **MTruyen** (`mtruyen.net`) ra `JsonMap`.
///
/// Site Next.js render phía server nên mọi thứ đều nằm trong HTML trả về:
/// - Danh sách: thẻ `<a class="group block bg-white ..." href="/truyen/{slug}">`
///   chứa ảnh bìa (`src="/_next/image?url=..."`), trạng thái, số chương, tên,
///   tác giả, thể loại.
/// - Chi tiết: `h1` (tên), khối `Tác giả:` + `Thể loại:` + trạng thái/số chương,
///   mô tả lấy từ JSON-LD `Book` (không nằm ngoài thân trang).
/// - Nội dung chương: khối `<div class="chapter-content" role="article">`.
class MtruyenParser {
  const MtruyenParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<a class="group block bg-white rounded-lg border[^"]*" href="/truyen/([a-z0-9-]+)">(.*?)(?=</a>)',
    dotAll: true,
  );
  static final RegExp _cardName = RegExp(
    r'<h3 class="font-medium text-sm[^"]*"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _cardAuthor = RegExp(
    r'<p class="text-xs text-gray-500 mt-1 truncate">(.*?)</p>',
    dotAll: true,
  );
  static final RegExp _cardStatus = RegExp(
    r'<span>(Đang ra|Hoàn thành)\s*</span><span>',
  );
  static final RegExp _cardChapters = RegExp(
    r'<span>(\d+)\s*<!-- -->\s*chương</span>',
  );
  static final RegExp _cardGenre = RegExp(
    r'<span class="text-\[10px\] px-1\.5 py-0\.5 bg-gray-100 text-gray-500 rounded">(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _imgSrc = RegExp(r'src="/_next/image\?url=([^&"]+)"');

  /// Danh sách truyện của trang list / thể loại / tìm kiếm — chung một khuôn thẻ.
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      final slug = m.group(1)!;
      if (!seen.add(slug)) continue;
      final card = m.group(2)!;
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.unescape(_cardName.firstMatch(card)?.group(1) ?? ''),
        'cover': _cover(card),
        'author': HtmlText.unescape(
          _cardAuthor.firstMatch(card)?.group(1) ?? '',
        ),
        'status': _cardStatus.firstMatch(card)?.group(1) ?? '',
        'latest': _int(_cardChapters.firstMatch(card)?.group(1)),
        'genres': [
          for (final g in _cardGenre.allMatches(card))
            HtmlText.unescape(g.group(1)!).trim(),
        ]..removeWhere((g) => g.isEmpty),
      });
    }
    return out;
  }

  /// Ảnh bìa — bóc tham số `url` của `/_next/image` để lấy đường thật.
  String _cover(String card) {
    final m = _imgSrc.firstMatch(card);
    if (m == null) return '';
    return _absPath(m.group(1)!);
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _detailAuthor = RegExp(
    r'<span>Tác giả:</span>\s*<span class="font-medium text-gray-900">(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _detailGenre = RegExp(
    r'href="/the-loai/[^"]+"[^>]*>\s*<div[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _detailStatus = RegExp(
    r'<svg.*?</svg>\s*(Đang ra|Hoàn thành)\s*</span>',
    dotAll: true,
  );
  static final RegExp _detailChapters = RegExp(
    r'<svg.*?</svg>\s*(\d+)\s*<!-- -->\s*chương</span>',
    dotAll: true,
  );

  /// Số `storyId` nằm trong RSC payload dạng `"storyId":8718` hoặc dạng
  /// escaped JSON `\"storyId\":3709` (trong self-serializing payload Next.js).
  static final RegExp _storyId = RegExp(r'\\?"storyId\\?":(\d+)');
  static final RegExp _ldJson = RegExp(
    r'<script type="application/ld\+json">(.*?)</script>',
    dotAll: true,
  );

  /// Trang chi tiết truyện. [id] là slug app đang giữ.
  JsonMap story(String html, {required String id}) {
    final name = _detailTitle.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': name == null ? '' : HtmlText.strip(name.group(1)!),
      'author': HtmlText.unescape(
        _detailAuthor.firstMatch(html)?.group(1) ?? '',
      ),
      'genres': [
        for (final m in _detailGenre.allMatches(html))
          HtmlText.unescape(m.group(1)!),
      ]..removeWhere((g) => g.isEmpty),
      'status': _detailStatus.firstMatch(html)?.group(1) ?? '',
      'latest': _int(_detailChapters.firstMatch(html)?.group(1)),
      'cover': _cover(html),
      'synopsis': _synopsis(html),
      'storyId': _int(_storyId.firstMatch(html)?.group(1)),
      'total': _int(_detailChapters.firstMatch(html)?.group(1)),
    };
  }

  /// Mô tả từ JSON-LD `Book` — không nằm ngoài thân trang.
  String _synopsis(String html) {
    for (final m in _ldJson.allMatches(html)) {
      try {
        final json = jsonDecode(m.group(1)!);
        final graph = json is Map ? json['@graph'] : null;
        final nodes = graph is List ? graph : [json];
        for (final node in nodes) {
          if (node is Map && node['@type'] == 'Book') {
            return (node['description']?.toString() ?? '').trim();
          }
        }
      } catch (_) {
        // bỏ qua khối JSON-LD hỏng, thử khối kế
      }
    }
    return '';
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div class="chapter-content[^"]*" role="article"[^>]*>(.*?)</div>\s*</div>',
    dotAll: true,
  );
  static final RegExp _pageTitle = RegExp(
    r'<title>(.*?)</title>',
    dotAll: true,
  );

  /// Nội dung chương từ `/chuong-{n}`. [id] là path `{slug}/chuong-{n}`.
  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html);
    final paragraphs = box == null
        ? const <String>[]
        : HtmlText.paragraphs(box.group(1)!);
    // Site không có nút điều hướng chương trước/sau SSR đáng tin — điều hướng
    // qua danh sách chương (select-list), vậy nên prev/next để trống.
    return {
      'id': id,
      'name': _chapterName(id, html),
      'index': _chapterIndex(id),
      'prev_id': null,
      'next_id': null,
      'paragraphs': paragraphs,
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreNav = RegExp(
    r'href="/the-loai/([a-z0-9-]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Thể loại lấy từ menu của bất kỳ trang nào — site không có endpoint riêng.
  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {
            'id': m.group(1),
            'slug': m.group(1),
            'name': HtmlText.unescape(m.group(2)!).trim(),
          },
    ];
  }

  // ------------------------------------------------------------- Tiện ích

  static String _absPath(String encoded) {
    try {
      final decoded = Uri.decodeComponent(encoded);
      return decoded.startsWith('/') ? decoded : '/$decoded';
    } catch (_) {
      return '';
    }
  }

  static int _int(String? raw) => int.tryParse(raw ?? '') ?? 0;

  static String _chapterName(String id, String html) {
    final m = _pageTitle.firstMatch(html);
    if (m == null) return '';
    // `<title>Chương N - {sách} | MTruyen` — lấy phần trước dấu `|`.
    return HtmlText.strip(m.group(1)!).split('|').first.trim();
  }

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
