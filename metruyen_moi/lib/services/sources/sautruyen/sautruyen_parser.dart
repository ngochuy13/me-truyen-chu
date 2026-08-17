import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Sâu Truyện** (`sautruyen.com`) ra `JsonMap`.
///
/// Site Next.js SSR trả markup rõ ràng:
/// - Danh sách: mỗi truyện là `<article class="group ...">` chứa
///   `<a href="/truyen/{slug}">`, `<img alt="{tên}">` và ảnh bìa trong
///   thuộc tính `src` (URL thẳng tới supabase).
/// - Chi tiết: tên trong `<title>`/tiêu đề, tác giả sau nhãn `Tác giả: `,
///   trạng thái trong `aria-label="Trạng thái: ..."`, số chương trong
///   `aria-label="Số chương: ..."`, thể loại là các link `/the-loai/{slug}`
///   quanh vùng `>Thể loại`, cốt truyện trong `og:description`.
/// - Chương: các `<a href=".../chuong-{n}-{tieu-de}">` trên trang chi tiết.
/// - Nội dung chương: khối `<div data-reading-content="true" ...>` bọc các `<p>`.
class SauTruyenParser {
  const SauTruyenParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<article\s+class="group[^"]*"[^>]*>(.*?)</article>',
    dotAll: true,
  );
  static final RegExp _cardLink = RegExp(
    r'href="(/truyen/([a-z0-9-]+))"',
  );
  static final RegExp _imgAlt = RegExp(
    r'<img[^>]+alt="([^"]*)"',
  );
  static final RegExp _imgSrc = RegExp(
    r'<img[^>]+src="(https://[^"]+\.(?:webp|png|jpe?g))"',
  );

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      final card = m.group(1)!;
      final link = _cardLink.firstMatch(card);
      if (link == null) continue;
      final slug = link.group(2)!;
      if (!seen.add(slug)) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.strip(_imgAlt.firstMatch(card)?.group(1) ?? ''),
        'author': '',
        'chapterCount': 0,
        'status': '',
        'genres': const <String>[],
        'cover': _imgSrc.firstMatch(card)?.group(1) ?? '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _title = RegExp(
    r'<title>([^<]*)<',
  );
  static final RegExp _author = RegExp(
    r'Tác giả:\s*<!-- -->([^<]+)</p>',
  );
  static final RegExp _status = RegExp(
    r'aria-label="Trạng thái:\s*([^"]+)"',
  );
  static final RegExp _chapterCount = RegExp(
    r'aria-label="Số chương:\s*([^"]+)"',
  );
  /// Link thể loại của truyện nằm trong `<div ...>Thể loại</h2><div ...>`
  /// ngay sau đó (các `<a href="/the-loai/...">`), đóng bằng `</section>`.
  static final RegExp _genreZone = RegExp(
    r'>Thể loại</h2>(.*?)</section>',
    dotAll: true,
  );
  static final RegExp _genreLink = RegExp(
    r'href="/the-loai/([a-z0-9-]+)"[^>]*>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _ogDescription = RegExp(
    r'<meta\s+property="og:description"\s+content="([^"]*)"',
  );

  JsonMap story(String html, {required String id}) {
    final title = _title.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final genreBox = _genreZone.firstMatch(html)?.group(1) ?? '';
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!.replaceFirst(' - Sâu Truyện', '')),
      'author': HtmlText.strip(_author.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final m in _genreLink.allMatches(genreBox))
          HtmlText.strip(m.group(2)!),
      ]..removeWhere((g) => g.isEmpty),
      'status': HtmlText.strip(_status.firstMatch(html)?.group(1) ?? ''),
      'chapterCount': Json.integer(
        _chapterCount.firstMatch(html)?.group(1)?.replaceAll(' chương', ''),
      ),
      'synopsis': HtmlText.strip(_ogDescription.firstMatch(html)?.group(1) ?? ''),
      'views': 0,
    };
  }

  // --------------------------------------------------------------- Chương

  static final RegExp _chapterLink = RegExp(
    r'href="(/truyen/[a-z0-9-]+/chuong-(\d+)-[^"]*)"',
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(2)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      final path = m.group(1)!;
      out.add({
        'id': '$bookId/${path.split('/').last}',
        'name': 'Chương $n',
        'index': n,
      });
    }
    out.sort((a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])));
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung nằm trong `<div data-reading-content="true" ...>` bọc các `<p>`.
  static final RegExp _contentBox = RegExp(
    r'<div[^>]*data-reading-content="true"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html)?.group(1);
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
    r'href="/the-loai/([a-z0-9-]+)"[^>]*>\s*([^<]+?)\s*</a>',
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

  // ------------------------------------------------------- Search (HTML)

  List<JsonMap> searchResults(String html) {
    final found = stories(html);
    // Trang tìm kiếm là render phía client — kết quả thường rỗng lúc SSR; vẫn
    // để cào chung card để không phụ thuộc intro page.
    return found;
  }

  // ------------------------------------------------------------- Tiện ích

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
