import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Truyện Kim Dung** (`truyenchukimdung`) ra `JsonMap`.
///
/// Site SSR tĩnh (không framework) — thích hợp bóc thẳng:
/// - Danh sách: `a.story-card` — ảnh bìa `div.cover > img`, tên `h2`, pill
///   trạng thái / số chương trong `.cover-tags span`, lượt đọc trong `.meta`.
/// - Chi tiết: `h1.story-title` (tên), `.meta .pill` (trạng thái Hoàn thành /
///   Đang ra…), mô tả `.story-description`, mục lục `.chapter-items li > a`
///   (đường `/truyen/{slug}/hoi-{n}-{slug}/`).
/// - Chương: nội dung toàn bộ trong `div.reader-content > p`.
class TruyenKimDungParser {
  const TruyenKimDungParser();

  // ------------------------------------------------------------ Danh sách

  /// Khối `a.story-card` — mỗi truyện một thẻ chứa ảnh bìa + tên.
  static final RegExp _card = RegExp(
    r'<a class="story-card"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _name = RegExp(r'<h2[^>]*>(.*?)</h2>', dotAll: true);
  static final RegExp _cover = RegExp(
    r'<img[^>]*src="([^"]+\.(?:png|jpe?g|webp)[^"]*)"',
  );
  static final RegExp _tag = RegExp(r'class="pill">([^<]+)<');

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      // Chỉ nhận card trỏ tới chính site `/truyen/...` (loại link ngoài).
      final href = m.group(1)!;
      if (!href.startsWith('/truyen/')) continue;
      // Slug là phân đoạn ngay sau `/truyen/` (có thể có dấu `/` cuối).
      final slug = href.substring('/truyen/'.length).split('/').first;
      if (slug.isEmpty || !seen.add(slug)) continue;
      final card = m.group(2)!;
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.strip(_name.firstMatch(card)?.group(1) ?? ''),
        'cover': _cover.firstMatch(card)?.group(1) ?? '',
        'status': _status(_tag.firstMatch(card)?.group(1) ?? ''),
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1 class="story-title"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _description = RegExp(
    r'<p class="story-description"[^>]*>(.*?)</p>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'status': _status(
        _pill(html, 'Hoàn thành') ?? _pill(html, 'Đang ra') ?? '',
      ),
      'synopsis': HtmlText.strip(_description.firstMatch(html)?.group(1) ?? ''),
      'cover': _cover.firstMatch(html)?.group(1) ?? '',
    };
  }

  /// Missa tìm pill trạng thái trong meta (dòng `class="pill">Hoàn thành<`).
  static String? _pill(String html, String word) {
    final m = RegExp(r'class="pill">\s*' + RegExp.escape(word)).firstMatch(html);
    return m == null ? null : word;
  }

  // --------------------------------------------------------------- Chương

  /// Mục lục: `<li><a href="/truyen/{slug}/hoi-{n}-{slug}">` — mọi chương
  /// render thẳng trên trang chi tiết; tên ở `<strong>` sau `<span>Hồi {n}</span>`.
  static final RegExp _chapterLink = RegExp(
    r'<a href="[^"]*/truyen/[^"]*/hoi-(\d+)-([a-z0-9-]+)"[^>]*>.*?<strong[^>]*>(.*?)</strong>',
    dotAll: true,
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      out.add({
        'id': '$bookId/hoi-${m.group(1)!}-${m.group(2)!}',
        'name': HtmlText.strip(m.group(3)!),
        'index': n,
      });
    }
    out.sort((a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])));
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung: toàn bộ `div.reader-content` + chuỗi `<p>`.
  static final RegExp _contentBox = RegExp(
    r'<div class="reader-content"[^>]*>(.*?)(?=<div class="reader-footer"|</main>|</article>|</body>)',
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

  // ------------------------------------------------- Tiện ích

  static String _status(String raw) => switch (raw) {
        'Hoàn thành' || 'Full' || 'Hoàn' => 'Hoàn thành',
        'Đang ra' || 'Còn tiếp' => 'Đang ra',
        _ => raw,
      };

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'hoi-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
