import 'dart:convert';

import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Etruyen** (`etruyen.online`) ra `JsonMap`.
///
/// Site Vue render phía server (mọi thứ nằm trong HTML trả về):
/// - Danh sách: thẻ `<a href="/truyen/{slug}">` chứa ảnh bìa và
///   `<h3 class="story-item__name">` (tên) + huy hiệu trạng thái (`Hoàn`).
/// - Chi tiết: tên, tác giả (trong `<meta name="description">`), thể loại
///   (`/the-loai/{slug}`), mô tả (JSON-LD / meta), bìa.
/// - Danh sách chương: các thẻ `rel="prefetch"` tới `/truyen/{slug}/chuong-{n}`
///   (SSR, một phần).
/// - Nội dung chương: `<div class="content-chapter">` chứa các `<p>`.
class EtruyenParser {
  const EtruyenParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<a\s+href="[^"]*/truyen/([a-z0-9-]+)"[^>]*class="d-block text-decoration-none">(.*?)(?=</a>)',
    dotAll: true,
  );
  static final RegExp _cardName = RegExp(
    r'<h3\s+class="[^"]*story-item__name[^"]*"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _img = RegExp(r'<img[^>]+src="([^"]+)"');
  static final RegExp _doneBadge = RegExp(r'>Hoàn<\/span>[\s\S]{0,60}');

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
        // Danh sách không có tác giả/số chương — mapper để trống là được.
        'author': '',
        'status': _doneBadge.hasMatch(card) ? 'Hoàn thành' : 'Đang ra',
        'genres': const <String>[],
      });
    }
    return out;
  }

  /// Ảnh bìa — đường tuyệt đối CDN (trquyen.8cache.com/...).
  String _cover(String card) => _img.firstMatch(card)?.group(1) ?? '';

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _genreLink = RegExp(
    r'href="[^"]*/the-loai/([a-z0-9-]+)">([^<]+)</a>',
  );
  static final RegExp _ldJson = RegExp(
    r'<script[^>]*application/ld\+json[^>]*>(.*?)</script>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final ld = _ld(html); // JSON-LD `Book` — nơi site ghi rõ tác giả/bìa/mô tả.
    final title = _detailTitle.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': title == null ? '' : HtmlText.strip(title.group(1)!),
      'author': _author(ld['author']),
      'genres': [
        for (final m in _genreLink.allMatches(html))
          HtmlText.unescape(m.group(2)!).trim(),
      ]..removeWhere((g) => g.isEmpty),
      'status': 'Đang ra',
      'cover': Json.text(ld['image']),
      'synopsis': Json.text(ld['description']),
      'views': 0,
      'latest': 0,
    };
  }

  /// Tên tác giả — JSON-LD `author` là `{"@type":"Person","name":...}` hoặc một
  /// chuỗi; chỉ lấy phần tên.
  static String _author(dynamic author) {
    if (author is Map && author['name'] != null) {
      return author['name'].toString();
    }
    return Json.text(author);
  }

  /// Khối JSON-LD `Book` đầu tiên (không phải khối breadcrumb).
  Map<String, dynamic> _ld(String html) {
    for (final m in _ldJson.allMatches(html)) {
      try {
        final json = jsonDecode(m.group(1)!);
        final node = _bookNode(json);
        if (node != null) return node;
      } catch (_) {
        // khối hỏng — thử khối kế
      }
    }
    return const {};
  }

  dynamic _bookNode(dynamic json) {
    final list = json is List ? json : [json];
    for (final n in list) {
      if (n is Map && n['@type'] == 'Book') return n;
    }
    return null;
  }

  // --------------------------------------------------------------- Chương

  /// Danh sách chương — bóc các đường `rel="prefetch" .../chuong-{n}`
  /// trên trang chi tiết (site SSR sẵn một phần; bỏ qua bìa/trang khác).
  static final RegExp _prefetchChapter = RegExp(
    r'rel="prefetch"\s+href="[^"]*/truyen/[a-z0-9-]+/chuong-(\d+)"',
  );

  /// Trang chi tiết → danh sách chương (theo thứ tự số).
  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _prefetchChapter.allMatches(html)) {
      final n = int.parse(m.group(1)!);
      if (!seen.add(n)) continue;
      out.add({'id': '$bookId/chuong-$n', 'name': 'Chương $n', 'index': n});
    }
    out.sort(
      (a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])),
    );
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div\s+class="content-chapter"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html);
    final paragraphs = box == null
        ? const <String>[]
        : HtmlText.paragraphs(box.group(1)!);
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
    r'href="[^"]*/the-loai/([a-z0-9-]+)">([^<]+)</a>',
  );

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

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
