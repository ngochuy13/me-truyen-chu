import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Rừng Truyện** (`rungtruyen.com`) ra `JsonMap`.
///
/// Site WordPress (theme Astra) SSR:
/// - Danh sách: `.category-item` chứa `.thumbnail-container` (ảnh bìa + huy
///   hiệu `.status-label complete|ongoing`), `.category-title` (tên · link
///   `/{genre}/{story}/`), `.category-author` (tác giả).
/// - Chi tiết: `<h1 class="page-title dmctitle">Truyện: {tên} | Tác giả: {tác
///   giả} | ...</h1>`, ảnh bìa `.category-thumbnail img`, thông tin `Tác giả:`,
///   cốt truyện `.archive-description`.
/// - Chương: 500 chương/tang SSR trong `.post-list`, mỗi chương là
///   `h2.entry-title > a href="/chuong-{n}-{slug}/"`.
/// - Nội dung: chuỗi `<p>` bắt đầu sau nút "Xem danh sách chương" đến
///   `</div><!-- .entry-content` (không nuốt phần footer/email).
class RungTruyenParser {
  const RungTruyenParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<div class="category-item">(.*?)(?=<div class="category-item">|</body>|</main>)',
    dotAll: true,
  );
  static final RegExp _title = RegExp(
    r'class="category-title"[^>]*>\s*<a href="([^"]*)/category/([a-z0-9-]+)/([a-z0-9-]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _author = RegExp(
    r'class="category-author"[^>]*>\s*<strong>Tác giả:</strong>\s*([^<]+)',
  );
  static final RegExp _statusLabel = RegExp(
    r'class="status-label\s+(\w+)"',
  );

  List<JsonMap> stories(String html, {required String host}) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      final card = m.group(1)!;
      final t = _title.firstMatch(card);
      if (t == null) continue;
      // Chỉ nhận card trỏ về chính site (loại quảng cáo/affiliate host khác).
      final hrefHost = Uri.tryParse(t.group(1)!)?.host;
      if (hrefHost == null || hrefHost != host) continue;
      final genre = t.group(2)!;
      final story = t.group(3)!;
      final key = '$genre/$story';
      if (!seen.add(key)) continue;
      out.add({
        // Id = `{genre}/{story}` để `bookPath` dựng đúng URL `/category/...`.
        'id': key,
        'slug': story,
        'name': HtmlText.strip(t.group(4)!),
        'author': HtmlText.strip(_author.firstMatch(card)?.group(1) ?? ''),
        'genres': <String>[genre],
        'status': _status(_statusLabel.firstMatch(card)?.group(1) ?? ''),
        'chapterCount': 0,
        'cover': _coverIn(card),
      });
    }
    return out;
  }

  /// Ảnh bìa của card — `<img>` nằm trong `.thumbnail-container` của card.
  String _coverIn(String card) {
    final img = RegExp(r'<img\s+src="([^"]+\/(?:[a-z0-9-]+)\.[a-z]{3,4})"')
        .firstMatch(card)
        ?.group(1);
    return img ?? '';
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1 class="page-title dmctitle">Truyện:\s*(.*?)\s*\|\s*Tác giả:\s*(.*?)\s*\|',
  );
  static final RegExp _metaAuthor = RegExp(
    r'<strong>Tác giả:</strong>\s*([^<]+)',
  );
  static final RegExp _thumbnail = RegExp(
    r'<div class="category-thumbnail"[^>]*>\s*<img src="([^"]+)"',
  );
  static final RegExp _description = RegExp(
    r'<div class="archive-description">(.*?)</div>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final desc = _description.firstMatch(html);
    return {
      'id': id,
      'slug': id.split('/').last,
      'name': HtmlText.strip(title.group(1)!),
      'author': HtmlText.strip(
        title.group(2) ?? _metaAuthor.firstMatch(html)?.group(1) ?? '',
      ),
      'genres': const <String>[],
      'status': '',
      'cover': _thumbnail.firstMatch(html)?.group(1) ?? '',
      'synopsis': HtmlText.strip(desc?.group(1) ?? ''),
      'views': 0,
    };
  }

  // --------------------------------------------------------------- Chương

  /// Các `<h2 class="entry-title"><a href=".../chuong-{n}-{slug}/">Chương {n}: ...
  static final RegExp _chapterLink = RegExp(
    r'<h2 class="entry-title"[^>]*>\s*<a href="[^"]*/chuong-(\d+)-([a-z0-9-]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      // Id thêm tiền tố bookId để tách [ChapterContent.bookId] (`{genre}/{story}`);
      // phần sau cuối giữ nguyên URL thật `/chuong-{n}-{slug}/`.
      out.add({
        'id': '$bookId/chuong-${m.group(1)!}-${m.group(2)!}',
        'name': HtmlText.strip(m.group(3)!),
        'index': n,
      });
    }
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Đoạn chữ của chương: chuỗi `<p>` nằm sau nút "Xem danh sách chương" tới
  /// link nhóm Facebook, hoặc tới `</div><!-- .entry-content` khi không có
  /// footer — cắt phần donate/email cuối trang.
  static final RegExp _contentBox = RegExp(
    r'Xem danh sách chương</a></div>(.*?)(?:<a href="https://www\.facebook\.com/groups/rungtruyen/"|</div><!-- \.entry-content)',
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

  /// Menu thể loại: `<a href="https://rungtruyen.com/category/{slug}/">Tên</a>`.
  static final RegExp _genreNav = RegExp(
    r'href="[^"]*/category/([a-z0-9-]+)/"[^>]*>\s*([^<]+?)\s*</a>',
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

  // ------------------------------------------------------------- Tiện ích

  static String _status(String raw) =>
      raw == 'complete' ? 'Hoàn thành' : 'Đang ra';

  static int _chapterIndex(String id) =>
      int.tryParse(
        RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '',
      ) ?? 0;
}
