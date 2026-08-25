import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyenmoiaz.com** (WordPress theme tự chế dòng mangaaz)
/// ra `JsonMap`. Site không phải Madara — khuôn đánh dấu riêng:
/// - Danh sách / thể loại / tìm kiếm: mỗi truyện là
///   `<a class="category-grid-card" href="https://truyenmoiaz.com/truyen/{slug}/">`
///   với tên `h3.category-grid-title`, bìa `img` trong `div.category-grid-cover`,
///   số chương trong `div.category-grid-meta`.
/// - Chi tiết `/{slug}/`: `h1.story-detail-title`, bìa
///   `div.story-cover-image > img`, thể loại `.story-detail-tag` trỏ
///   `/the-loai/{slug}`, trạng thái + dịch giả trong `.story-meta-item
///   .meta-value`, chương `a` trỏ `/{slug}/chuong-{n}/`.
/// - Nội dung: `div.reader-content#readerContent` với `<p>`, điều hướng
///   `a.reader-nav-btn` (id `btnPrevChapter*/btnNextChapter*`).
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống dữ liệu — mọi hàm trả
/// rỗng, không ném lỗi.
class TruyenMoaZParser {
  const TruyenMoaZParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _card = RegExp(
    r'<a[^>]*class="category-grid-card"[^>]*>.*?</a>',
    dotAll: true,
  );
  static final RegExp _cardSlug = RegExp(
    r'<a[^>]*href="https://[^"]*/([a-z0-9-]+)/"[^>]*class="category-grid-card"',
  );
  static final RegExp _cardTitle = RegExp(
    r'<h3 class="category-grid-title"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _cardChapters = RegExp(r'(\d+)\s*chương');
  static final RegExp _cardCover = RegExp(r'<img[^>]*src="([^"]+)"');

  List<JsonMap> stories(String html) => [
    for (final m in _card.allMatches(html)) _storyItemOf(m.group(0)!),
  ];

  JsonMap _storyItemOf(String block) {
    final slug = _cardSlug.firstMatch(block)?.group(1) ?? '';
    return {
      'id': slug,
      'slug': slug,
      'name': _clean(_cardTitle.firstMatch(block)?.group(1) ?? ''),
      'author': '',
      'status': '',
      'genres': <String>[],
      'chapters': _number(_cardChapters.firstMatch(block)?.group(1)),
      'latest': 0,
      'cover': _cardCover.firstMatch(block)?.group(1) ?? '',
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1[^>]*class="[^"]*story-detail-title[^"]*"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _detailCover = RegExp(
    r'<div[^>]*class="[^"]*story-cover-image[^"]*"[^>]*>.*?<img[^>]*src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _genreAnchor = RegExp(
    r'<a[^>]*href="[^"]*/the-loai/([a-z0-9-]+)/?"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _metaValue = RegExp(
    r'class="[^"]*story-meta-item[^"]*"[^>]*>.*?class="[^"]*meta-value[^"]*"[^>]*>(.*?)<',
    dotAll: true,
  );
  static final RegExp _synopsis = RegExp(
    r'<div[^>]*class="[^"]*story-detail-desc[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/{slug}/` — id là slug.
  JsonMap story(String html, {required String fallbackId}) {
    final title = _detailTitle.firstMatch(html);
    if (title == null) return const {};
    final genres = <String>{};
    for (final m in _genreAnchor.allMatches(html)) {
      final name = _clean(m.group(2)!);
      if (name.isNotEmpty) genres.add(name);
    }
    final metas = [
      for (final m in _metaValue.allMatches(html)) _clean(m.group(1)!),
    ].where((s) => s.isNotEmpty).toList();
    return {
      'id': fallbackId,
      'slug': fallbackId,
      'name': _clean(title.group(1)!),
      'author': '',
      'author_id': '',
      'status': metas.isNotEmpty ? metas.first : '',
      'genres': genres.toList(),
      'chapters': 0,
      'latest': 0,
      'cover': _detailCover.firstMatch(html)?.group(1) ?? '',
      'synopsis': _synopsisMulti(_synopsis.firstMatch(html)?.group(1) ?? ''),
      'rating': 0,
    };
  }

  // ------------------------------------------------- danh sách chương

  static final RegExp _chapterLink = RegExp(
    r'<a[^>]*href="https://[^"]*/([a-z0-9-]+/chuong-(\d+))/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Danh sách chương của trang `/{slug}/` — id `{slug}/chuong-{n}`.
  List<JsonMap> chapters(String html, {required String storyId}) {
    final seen = <int>{};
    final list = [
      for (final m in _chapterLink.allMatches(html))
        if (seen.add(int.parse(m.group(2)!)))
          {
            'id': '$storyId/chuong-${m.group(2)}',
            'name': _chapterTitle(m.group(3)!),
            'index': int.parse(m.group(2)!),
          },
    ]..sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
    return list;
  }

  // ------------------------------------------------------ Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div[^>]*id="readerContent"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true);
  static final RegExp _navBtn = RegExp(
    r'<a[^>]*id="(btn(?:Prev|Next)Chapter(?:Top)?)"[^>]*href="([^"]+)"',
  );
  static final RegExp _titleTag = RegExp(r'<title>(.*?)</title>', dotAll: true);

  /// Nội dung chương từ trang `/{slug}/chuong-{n}/`.
  JsonMap chapterContent(String html, {required String storyId}) {
    final box = _contentBox.firstMatch(html);
    final paragraphs = box == null
        ? const <String>[]
        : [
            for (final p in _paragraph.allMatches(box.group(1)!))
              _clean(p.group(1)!),
          ].where((s) => s.isNotEmpty).toList();
    final nav = {
      for (final m in _navBtn.allMatches(html))
        (m.group(1)!.startsWith('btnPrev') ? 'prev_chap' : 'next_chap'): _navId(
          m.group(2)!,
          storyId,
        ),
    };
    return {
      'id': '',
      'name': _chapterTitleFromTag(html),
      'index': _indexFrom(html),
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': nav['prev_chap'],
      'next_id': nav['next_chap'],
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreNav = RegExp(
    r'<a[^>]*href="[^"]*/the-loai/([a-z0-9-]+)/?"[^>]*>\s*([^<]{1,40}?)\s*</a>',
    dotAll: true,
  );

  /// Thể loại từ khối menu thể loại trên trang chủ.
  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {'id': m.group(1), 'name': _clean(m.group(2)!), 'slug': m.group(1)},
    ];
  }

  // ------------------------------------------------------------- Tiện ích

  static List<String> _synopsisMulti(String raw) => HtmlText.paragraphs(raw);

  static String _chapterTitle(String raw) {
    // "Chương 8: Tiêu đề" giữ nguyên; link "Đọc từ đầu" không có số thì bỏ.
    final text = _clean(raw);
    return text.startsWith(RegExp(r'Chương\s')) ? text : '';
  }

  static String _chapterTitleFromTag(String html) {
    final m = _titleTag.firstMatch(html);
    if (m == null) return '';
    // "... - Chương {n}: Tiêu đề | Tên Site".
    final body = HtmlText.strip(
      m.group(1)!.split(RegExp(r'\s*\|\s*')).first.trim(),
    );
    final i = body.indexOf(RegExp(r'Chương\s'));
    return i < 0 ? body : body.substring(i);
  }

  static int _indexFrom(String html) {
    final m = RegExp(r'/chuong-(\d+)').firstMatch(html);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String? _navId(String url, String storyId) {
    if (url.isEmpty || url.startsWith('javascript') || url.contains('void')) {
      return null;
    }
    final m = RegExp(r'/([a-z0-9-]+)/chuong-(\d+)').firstMatch(url);
    if (m == null) return null;
    if (m.group(1) != storyId) return null; // chỉ điều hướng trong cùng truyện
    return '$storyId/chuong-${m.group(2)}';
  }

  static String _clean(String raw) => HtmlText.strip(raw);

  static int _number(String? s) {
    if (s == null) return 0;
    return int.tryParse(s.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
  }
}
