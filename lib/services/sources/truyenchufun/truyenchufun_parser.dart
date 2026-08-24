import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyenchu.fun** ra `JsonMap`.
///
/// WordPress custom post type `truyen` (truyện) + `chapter` (chương). Mọi trang
/// render server. Id truyện là **slug** (`/truyen/{slug}/`); id chương là
/// **chapterSlug** (`/chapter/{chapterSlug}/`, có thể là `chuong-N-ten` hoặc một
/// số nguyên như `890`).
///
/// Cấu trúc chính:
/// - Danh sách (trang chủ / thể loại / trạng thái / tác giả / tìm kiếm): các
///   `<article>` mang class `... type-truyen ...`, tựa là
///   `h2.entry-title > a[href=/truyen/{slug}/]`, bìa `img` trong
///   `.truyen-cover-acf`, lượt xem `.truyen-views-home`, tóm tắt `.entry-summary`.
/// - Detail `/truyen/{slug}/`: `.story-taxonomies` (Tác giả/Tình trạng/Genre),
///   `.truyen-views-box` (lượt xem), `.entry-content` (tóm tắt) rồi
///   `ul.list-chapters` (danh sách chương, đủ trong 1 trang).
/// - Chương `/chapter/{chapterSlug}`: nội dung các `<p class="wp-block-paragraph">`
///   trong `.entry-content` (bỏ luôn khối điều hướng `.chapter-navigation-auto`),
///   nav `.cnav-btn.cnav-next` / `.cnav-btn.cnav-prev`, link về truyện
///   `.cnav-btn.cnav-back` cho biết `bookId`.
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống — mọi hàm trả rỗng.
class TruyenChuFunParser {
  const TruyenChuFunParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _article = RegExp(
    r'<article id="post-\d+" class="([^"]*)"[^>]*>(.*?)</article>',
    dotAll: true,
  );
  static final RegExp _titleLink = RegExp(
    r'<h2 class="entry-title"[^>]*><a href="https://[^"]*/truyen/([^"/]+)/?"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(
    r'<div class="truyen-cover-acf"[^>]*>\s*<img src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _viewsHome = RegExp(
    r'<span class="truyen-views-home"[^>]*>.*?(\d+)\s*lượt xem',
    dotAll: true,
  );
  static final RegExp _summary = RegExp(
    r'<div class="entry-summary"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách — lọc bỏ `<article>` của `chapter`
  /// (chỉ trang tìm kiếm trộn hai loại; danh sách thường chỉ có `truyen`).
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    for (final m in _article.allMatches(html)) {
      if (!m.group(1)!.contains('type-truyen')) continue;
      final s = _storyFromBlock(m.group(2)!);
      if (s.isNotEmpty) out.add(s);
    }
    return out;
  }

  JsonMap _storyFromBlock(String block) {
    final title = _titleLink.firstMatch(block);
    if (title == null) return const {};
    return {
      'id': title.group(1)!,
      'slug': title.group(1)!,
      'name': HtmlText.strip(title.group(2)!),
      'cover': _cover.firstMatch(block)?.group(1) ?? '',
      'views': _number(_viewsHome.firstMatch(block)?.group(1)),
      'synopsis': _summaryBody(block),
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _name = RegExp(
    r'<h1 class="entry-title"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _taxonomy = RegExp(
    r'<div class="story-taxonomies">(.*?)</div>\s*</div>',
    dotAll: true,
  );
  static final RegExp _authorLink = RegExp(
    r'<a href="https://[^"]*/tac-gia/([^"/]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genreLink = RegExp(
    r'<a href="https://[^"]*/genre/([^"/]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _viewsBox = RegExp(
    r'<div class="truyen-views-box"[^>]*>.*?<span[^>]*>(\d+)</span>\s*lượt xem',
    dotAll: true,
  );
  static final RegExp _chapterList = RegExp(
    r'<ul class="list-chapters">(.*?)</ul>',
    dotAll: true,
  );
  static final RegExp _chapterLink = RegExp(
    r'<a href="https://[^"]*/chapter/([^"/]+)/?">\s*(.*?)\s*</a>',
    dotAll: true,
  );
  /// Điểm ngắt tóm tắt: khối "Danh sách chương" nằm ngay trong `.entry-content`.
  static final RegExp _chapterHeading = RegExp(r'<h3>Danh sách chương</h3>');
  /// Khối `.truyen-views-box` (lượt xem) nằm đầu `.entry-content`.
  static final RegExp _viewsBoxWhole = RegExp(
    r'<div class="truyen-views-box"[^>]*>.*?</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/truyen/{slug}/` — kèm danh sách chương.
  JsonMap story(String html, {required String id}) {
    final name = _name.firstMatch(html);
    if (name == null) return const {}; // soft 404
    final tax = _taxonomy.firstMatch(html)?.group(1) ?? '';
    final author = _authorLink.firstMatch(tax);
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(name.group(1)!),
      'author': author == null ? '' : HtmlText.strip(author.group(2)!),
      'author_id': author?.group(1) ?? '',
      'status': _statusName(tax),
      'genres': [
        for (final g in _genreLink.allMatches(tax))
          HtmlText.strip(g.group(2)!),
      ],
      'cover': _cover.firstMatch(html)?.group(1) ?? '',
      'views': _number(_viewsBox.firstMatch(html)?.group(1)),
      'synopsis': _synopsis(html),
      'latest': _chapterLink.allMatches(_chapterListBody(html)).length,
    };
  }

  /// Danh sách chương (đủ trong 1 trang chi tiết).
  List<JsonMap> chapters(String html) => [
    for (final m in _chapterLink.allMatches(_chapterListBody(html)))
      {
        'id': m.group(1)!,
        'name': HtmlText.strip(m.group(2)!),
        'index': _chapterIndex(m.group(1)!, m.group(2)!),
      },
  ];

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div class="entry-content" itemprop="text">(.*)',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(
    r'<p class="wp-block-paragraph"[^>]*>(.*?)</p>',
    dotAll: true,
  );
  static final RegExp _cnavNext = RegExp(
    r'<a href="https://[^"]*/chapter/([^"/]+)/?" class="cnav-btn cnav-next"',
  );
  static final RegExp _cnavPrev = RegExp(
    r'<a href="https://[^"]*/chapter/([^"/]+)/?" class="cnav-btn cnav-prev"',
  );
  static final RegExp _backLink = RegExp(
    r'<a href="https://[^"]*/truyen/([^"/]+)/?" class="cnav-btn cnav-back"',
  );

  /// Nội dung chương từ trang `/chapter/{chapterSlug}` — chỉ lấy các đoạn
  /// `<p class="wp-block-paragraph">`, bỏ hẳn khối điều hướng.
  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html);
    final title = _name.firstMatch(html);
    final name = title == null ? '' : HtmlText.strip(title.group(1)!);
    final body = box?.group(1) ?? '';
    final paragraphs = [
      for (final p in _paragraph.allMatches(body))
        HtmlText.strip(p.group(1)!),
    ].where((s) => s.isNotEmpty).toList();
    return {
      'id': id,
      'name': name,
      'index': _chapterIndex(id, name),
      'book_id': _backLink.firstMatch(html)?.group(1) ?? '',
      'paragraphs': paragraphs,
      'prev_id': _navId(_cnavPrev.firstMatch(html)?.group(1)),
      'next_id': _navId(_cnavNext.firstMatch(html)?.group(1)),
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreNav = RegExp(
    r'href="https://[^"]*/genre/([a-z0-9-]+)"[^>]*>([^<]+)</a>',
  );

  /// Thể loại lấy từ menu điều hướng trang chủ — site không có 1 endpoint nào.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _genreNav.allMatches(html)) {
      final id = m.group(1)!;
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': HtmlText.strip(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích

  static String _chapterListBody(String html) =>
      _chapterList.firstMatch(html)?.group(1) ?? '';

  /// Tóm tắt trang chi tiết = phần `.entry-content` trước khối "Danh sách
  /// chương", đã bỏ khối lượt xem đầu bài. (Trang danh sách có `.entry-summary`
  /// riêng, không dùng đường này.)
  static String _synopsis(String html) {
    // Cắt html tại khối "Danh sách chương" (nếu có).
    final cut = _chapterHeading.firstMatch(html)?.start ?? html.length;
    final head = html.substring(0, cut);
    final box = RegExp(
      r'<div class="entry-content" itemprop="text">(.*)$',
      dotAll: true,
    ).firstMatch(head);
    if (box == null) return '';
    return _paragraphs(box.group(1)!.replaceAll(_viewsBoxWhole, ''));
  }

  static String _summaryBody(String block) => _paragraphs(
    (block.isEmpty || !block.contains('entry-summary'))
        // Khối không phải `.entry-summary` (vd bị cắt mất thẻ bọc) -> coi như
        // một chuỗi HTML thường, bóc paragraph trực tiếp.
        ? block
        // Ngược lại chỉ lấy text bên trong `.entry-summary`.
        : _summary.firstMatch(block)?.group(1) ?? '',
  );

  /// Bóc các đoạn trong một khối HTML, bỏ dòng "read more".
  static String _paragraphs(String block) => HtmlText.paragraphs(
    block.replaceAll(
      RegExp(r'<p class="read-more-container".*?</p>', dotAll: true),
      '',
    ),
  ).join('\n');

  static String _statusName(String tax) {
    final m = RegExp(r'Tình trạng\s*:.*?rel="tag">(.*?)</a>', dotAll: true)
        .firstMatch(tax);
    return m == null ? '' : HtmlText.strip(m.group(1)!);
  }

  static String? _navId(String? slug) =>
      slug == null || slug.isEmpty ? null : slug;

  /// Index chương — ưu tiên `chuong-N`, còn không bám vào "Chương N:" trong tên.
  static int _chapterIndex(String slug, String name) {
    final a = RegExp(r'chuong-(\d+)').firstMatch(slug);
    if (a != null) return int.tryParse(a.group(1)!) ?? 0;
    final b = RegExp(r'Chương\s*(\d+)', caseSensitive: false).firstMatch(name);
    return b == null ? 0 : int.tryParse(b.group(1)!) ?? 0;
  }

  static int _number(String? raw) => int.tryParse(raw ?? '') ?? 0;
}
