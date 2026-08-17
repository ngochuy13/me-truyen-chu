import 'dart:convert';

import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **TruyệnHot** (`truyenhot.net`) ra `JsonMap`.
///
/// Site SSR trả đủ markup:
/// - Danh sách: khối `<a href="/truyen/{slug}" class="sl-card" id="sl-{id}">`
///   chứa `.sl-title` (tên), `.sl-meta` (tác giả · số chương · lượt xem),
///   `.sl-tags` (thể loại + huy hiệu `Full`).
/// - Chi tiết: `<h1 itemprop="name">` (tên), liên kết tác giả `itemprop="author"`,
///   trạng thái `.badge` `Hoàn thành`/`Đang ra`, thể loại `rel="tag"`,
///   cốt truyện `#storyDescription` (ngắt đoạn theo `<br/>`).
/// - Danh sách chương: các `<a href=".../chuong-{n}">` trên trang chi tiết.
/// - Nội dung chương: trang chương nhúng đường `fetch` tới file tĩnh trên CDN
///   (`.../stories/{storyId}/{n}.html`) — bóc nội dung từ file đó.
class TruyenHotParser {
  const TruyenHotParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<a\s+href="/truyen/([a-z0-9-]+)"[^>]*class="sl-card"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _title = RegExp(
    r'<h3\s+class="[^"]*sl-title[^"]*"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _metaAuthor = RegExp(
    r'<span>\s*<i class="bi bi-pen[^"]*"></i>([^<]+)</span>',
  );
  static final RegExp _metaCount = RegExp(
    r'<span>\s*<i class="bi bi-book[^"]*"></i>([^<]+)</span>',
  );
  static final RegExp _tag = RegExp(
    r'<span\s+class="[^"]*sl-tag[^"]*"[^>]*>\s*([^<]+?)\s*</span>',
  );
  static final RegExp _full = RegExp(r'<span\s+class="[^"]*sl-tag-full[^"]*"');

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
        'name': HtmlText.strip(_title.firstMatch(card)?.group(1) ?? ''),
        'author': HtmlText.strip(_metaAuthor.firstMatch(card)?.group(1) ?? ''),
        'chapterCount': Json.integer(_metaCount.firstMatch(card)?.group(1)),
        'status': _full.hasMatch(card) ? 'Hoàn thành' : 'Đang ra',
        'genres': [
          for (final t in _tag.allMatches(card))
            HtmlText.strip(t.group(1)!),
        ]..removeWhere((g) => g.isEmpty),
        'cover': '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1[^>]*itemprop="name"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _authorLink = RegExp(
    r'<a[^>]*itemprop="author"[^>]*>\s*(.*?)\s*</a>',
    dotAll: true,
  );
  static final RegExp _statusBadge = RegExp(
    r'Trạng thái:</span>\s*<span\s+class="[^"]*badge[^"]*"[^>]*>\s*([^<]+?)\s*</span>',
    dotAll: true,
  );
  static final RegExp _genreTag = RegExp(
    r'<a\s+href="[^"]*/the-loai/[a-z0-9-]+"[^>]*rel="tag"[^>]*>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _synopsis = RegExp(
    r'id="storyDescription"[^>]*>(.*?)</div>',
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
      'author': HtmlText.strip(_authorLink.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final m in _genreTag.allMatches(html))
          HtmlText.strip(m.group(1)!),
      ]..removeWhere((g) => g.isEmpty),
      'status': HtmlText.strip(_statusBadge.firstMatch(html)?.group(1) ?? ''),
      // Cốt truyện ngắt đoạn theo `<br/>` — gộp đủ cả khối rồi cho mapper/cấp
      // cao cắt đoạn. Giữ nguyên thẻ để [HtmlText] phân đoạn đúng.
      'synopsis': HtmlText.strip(synopsisBox?.group(1) ?? ''),
      'views': 0,
    };
  }

  // --------------------------------------------------------------- Chương

  /// Các `<a href=".../truyen/{slug}/chuong-{n}">` trên trang chi tiết.
  static final RegExp _chapterLink = RegExp(
    r'href="[^"]*/truyen/[a-z0-9-]+/chuong-(\d+)"',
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

  /// Nội dung chương nằm inline trong trang: `<div id="chapterText" ...>` (bản
  /// `pre-line`) hoặc `id="chapterContent"`. Lấy phần text rồi tách đoạn.
  static final RegExp _chapterBody = RegExp(
    r'<div\s+id="chapter(?:Text|Content)"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _chapterBody.firstMatch(html)?.group(1);
    final paragraphs = box == null
        ? const <String>[]
        : HtmlText
              .paragraphs(box)
              .where((p) => p.length > 5)
              .toList();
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
    r'href="[^"]*/the-loai/([a-z0-9-]+)"[^>]*>\s*([^<]+?)\s*</a>',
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

  // ------------------------------------------------------- Search (JSON)

  List<JsonMap> searchResults(String body) {
    dynamic json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      return const [];
    }
    if (json is! List) return const [];
    final out = <JsonMap>[];
    for (final e in json) {
      if (e is! Map) continue;
      final slug = e['slug'];
      if (slug == null || '$slug'.isEmpty) continue;
      out.add({
        'id': '$slug',
        'slug': '$slug',
        'name': Json.text(e['title']),
        'author': Json.text(e['author_name'], or: 'Đang cập nhật'),
        'chapterCount': Json.integer(e['total_chapters']),
        'viewCount': Json.integer(e['total_views']),
        'status': '',
        'genres': const <String>[],
        'cover': '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
