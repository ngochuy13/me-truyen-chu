import '../../json.dart';

/// Cào HTML của **mọi nguồn WordPress theme Madara** (wp-manga) ra `JsonMap`.
///
/// Các nguồn Madara chia sẻ cùng khuôn HTML (theme wp-manga):
/// - Danh sách: `div.page-item-detail` (ảnh `img.img-responsive` + tên
///   `div.post-title h3 > a`).
/// - Chi tiết: `.profile-manga .post-title h1` (tên), `.summary_image > a > img`
///   (bìa), `.author-content > a` (tác giả), `.genres-content > a` (thể loại),
///   `.post-content_item .summary-content` (trạng thái), synopsis trong
///   `.manga-excerpt` / `.summary__content`.
/// - Danh sách chương: **AJAX** — `li.wp-manga-chapter > a` (URL `/chuong-N/`).
/// - Nội dung chương: `.reading-content > .text-left > p`.
///
/// Cấu hình riêng từng site (prefix slug, đường genre/tác giả, search...) nằm
/// trong [`MadaraSite`](madara_site.dart) — parser chỉ bám lớp class chuẩn theme.
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống — mọi hàm trả rỗng, không
/// ném lỗi.
class MadaraParser {
  const MadaraParser();

  // ------------------------------------------------------------ Danh sách

  /// Một mục truyện — id là slug, lấy từ link `h3 > a` hoặc `img` (bìa).
  static final RegExp _itemThumb = RegExp(
    r'<a href="([^"]*)/([^"/]+)/"[^>]*>\s*<img[^>]*src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _itemTitle = RegExp(
    r'<h3[^>]*>\s*<a href="[^"]*/([^"/]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Mục truyện từ danh sách (home / genre / search).
  ///
  /// Quét từng khối `post-title` (mỗi item có một cái) — ổn định hơn bóc nguyên
  /// `div.page-item-detail` (nested khó cân bằng). Giữ thứ tự nguồn trả về.
  List<JsonMap> stories(String html) {
    final thumbs = _itemThumb.allMatches(html).toList();
    return [
      for (final t in _itemTitle.allMatches(html)) _storyFromTitle(t, thumbs),
    ];
  }

  JsonMap _storyFromTitle(Match t, List<RegExpMatch> thumbs) {
    final slug = t.group(1)!;
    // Ảnh: khối thumb có cùng slug với title; fallback tấm đầu tiên.
    Match? thumb;
    for (final m in thumbs) {
      if (m.group(2) == slug) {
        thumb = m;
        break;
      }
    }
    thumb ??= thumbs.isEmpty ? null : thumbs.first;
    return {
      'id': slug,
      'slug': slug,
      'name': _clean(t.group(2)!),
      'cover': thumb?.group(3) ?? '',
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<div class="post-title[^"]*"[^>]*>\s*<h1[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _detailPoster = RegExp(
    r'<div class="summary_image[^"]*"[^>]*>\s*<a[^>]*>\s*<img[^>]*src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _authorContent = RegExp(
    r'class="author-content[^"]*"[^>]*>\s*<a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genresContent = RegExp(
    r'class="genres-content[^"]*"[^>]*>(.*?)(?=</div>\s*</div>)',
    dotAll: true,
  );
  static final RegExp _genreAnchor = RegExp(r'<a[^>]*>(.*?)</a>', dotAll: true);
  static final RegExp _summaryBlock = RegExp(
    r'<div class="post-content_item"[^>]*>\s*<div class="summary-heading">\s*<h5>([^<]+)</h5>.*?</div>\s*<div class="summary-content"[^>]*>(.*?)</(?:div|span)>',
    dotAll: true,
  );
  static final RegExp _synopsisBox = RegExp(
    r'<div class="(?:manga-excerpt|summary__content[^"]*|description-summary[^"]*)[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện — id là slug.
  JsonMap story(String html, {required String fallbackId}) {
    final title = _detailTitle.firstMatch(html);
    final poster = _detailPoster.firstMatch(html);
    final author = _authorContent.firstMatch(html);
    final genres = [
      for (final m in _genreAnchor.allMatches(
        _genresContent.firstMatch(html)?.group(1) ?? '',
      ))
        _clean(m.group(1)!),
    ]..removeWhere((g) => g.isEmpty);
    return {
      'id': fallbackId,
      'slug': fallbackId,
      'name': _clean(title?.group(1) ?? ''),
      'author': author != null ? _clean(author.group(1)!) : '',
      'authorId': _authorSlug(html),
      'genres': genres,
      'status': _status(html),
      'cover': poster?.group(1) ?? '',
      'synopsis': _clean(_synopsisBox.firstMatch(html)?.group(1) ?? ''),
      'latest': 0,
    };
  }

  // ------------------------------------------------- Danh sách chương (AJAX)

  static final RegExp _chapterBlock = RegExp(
    r'<li[^>]*class="wp-manga-chapter[^"]*"[^>]*>(.*?)</li>',
    dotAll: true,
  );

  static final RegExp _chapterAnchor = RegExp(
    r'<a href="([^"]*)"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Tách `chuong-{n}` hoặc `chuong-{n}-{slug}` khỏi href chương. Id chương app
  /// dùng là **đường dẫn đầy đủ** (`{bookId}/(chuong-N[-slug])`) — vì một số nguồn
  /// Madara nối hậu tố tiêu đề sau số chương (`chuong-513-giup-nguoi-lam-niem-vui/`),
  /// và runtime chỉ tra id ngược về URL, không đoán lại từ số.
  static final RegExp _chapterPath = RegExp(r'/(chuong-[0-9]+(?:-[^/]+)?)/?$');

  static final RegExp _chapterNumber = RegExp(r'chuong-(\d+)');

  /// Số chương = con số **ngay sau** `chuong-`. Không gom mọi chữ số trong
  /// slug: `chuong-188-2` (phần 2 của chương 188, gaumeoteam) phải là 188 chứ
  /// không phải 1882.
  static int chapterIndex(String path) =>
      int.tryParse(_chapterNumber.firstMatch(path)?.group(1) ?? '') ?? 0;

  /// Danh sách chương từ response AJAX — id `{bookId}/(chuong-N[-slug])`.
  ///
  /// AJAX trả mới → cũ; chương tách phần (`188`, `188-2`) trùng số nên giữ thứ
  /// tự nguồn làm khoá phụ (`List.sort` không ổn định).
  List<JsonMap> chapters(String html, {required String storyId}) {
    final found = <(int, JsonMap)>[];
    for (final block in _chapterBlock.allMatches(html)) {
      final a = _chapterAnchor.firstMatch(block.group(1)!);
      if (a == null) continue;
      final path = _chapterPath.firstMatch(a.group(1)!)?.group(1) ?? '';
      final num = chapterIndex(path);
      if (num == 0) continue;
      found.add((
        found.length,
        {
          'id': '$storyId/$path',
          // Chữ trong `<a>` — không lấy dòng đầu của cả khối: có theme xuống
          // dòng ngay sau `<li>` (tên ra rỗng), khối còn kèm ngày đăng.
          'name': _clean(a.group(2)!),
          'index': num,
        },
      ));
    }
    found.sort((x, y) {
      final byIndex = (x.$2['index'] as int).compareTo(y.$2['index'] as int);
      return byIndex != 0 ? byIndex : y.$1.compareTo(x.$1);
    });
    return [for (final (_, chapter) in found) chapter];
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    // Lớp chính xác `reading-content` (KHÔNG phải `reading-content-wrap` — wrap
    // bọc cả tiêu đề chương). Kết thúc khối khi gặp thanh công cụ / chương sau /
    // widget "có thể bạn quan tâm" — linh hoạt giữa các theme Madara.
    r'<div class="reading-content"[^>]*>(.*?)'
    r'(?=</div>\s*<div[^>]*(?:id="text-chapter-toolbar"|class="entry-header footer")'
    r'|<div class="reading-content|<h5 class="widget-title)',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true);
  static final RegExp _anchorTag = RegExp(r'<a\s[^>]*>');
  static final RegExp _href = RegExp(r'href="([^"]+)"');
  static final RegExp _prevClass = RegExp(r'class="[^"]*\bprev_page\b');
  static final RegExp _nextClass = RegExp(r'class="[^"]*\bnext_page\b');
  static final RegExp _titleTag = RegExp(r'<title>(.*?)</title>', dotAll: true);

  /// `<h1 id="chapter-heading">Tên truyện - Chương N</h1>` (gaumeoteam) — tên
  /// truyện đứng **trước** nên không cắt theo `<title>` được.
  static final RegExp _chapterHeading = RegExp(
    r'<h1[^>]*id="chapter-heading"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _fromChuong = RegExp(r'(Chương\s*\d.*)$');

  JsonMap chapterContent(String html, {required String storyId}) {
    final box = _contentBox.firstMatch(html);
    final paragraphs = <String>[];
    if (box != null) {
      for (final p in _paragraph.allMatches(box.group(1)!)) {
        final s = _clean(p.group(1)!);
        if (s.isNotEmpty) paragraphs.add(s);
      }
    }
    return {
      'id': '',
      'name': _chapterTitle(html),
      'index': 0,
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': _navChapter(_navHref(html, _prevClass), storyId),
      'next_id': _navChapter(_navHref(html, _nextClass), storyId),
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _navGenre = RegExp(
    r'<a[^>]*href="[^"]*/(?:the-loai|theloai|manga-genre)/([^"/]+)/"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Thể loại từ sidebar/khối genre của Madara.
  List<JsonMap> categories(String html) => [
    for (final m in _navGenre.allMatches(html))
      {'id': m.group(1), 'slug': m.group(1), 'name': _clean(m.group(2)!)},
  ];

  // ------------------------------------------------------------- Tiện ích

  static String _clean(String raw) => raw
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _chapterTitle(String html) {
    final heading = _chapterHeading.firstMatch(html);
    final fromHeading = heading == null
        ? null
        : _fromChuong.firstMatch(_clean(heading.group(1)!))?.group(1);
    if (fromHeading != null) return fromHeading;
    final m = _titleTag.firstMatch(html);
    if (m == null) return '';
    return _clean(m.group(1)!.split(RegExp(r'\s*[-|]\s*')).first);
  }

  /// Link điều hướng có class [cls] — `class` và `href` đứng thứ tự nào cũng
  /// được (gaumeoteam: `<a href=".." class="btn next_page">`).
  static String? _navHref(String html, RegExp cls) {
    for (final m in _anchorTag.allMatches(html)) {
      final tag = m.group(0)!;
      if (cls.hasMatch(tag)) return _href.firstMatch(tag)?.group(1);
    }
    return null;
  }

  static String? _navChapter(String? url, String storyId) {
    if (url == null) return null;
    final m = _chapterPath.firstMatch(url);
    if (m == null) return null;
    return '$storyId/${m.group(1)}';
  }

  static String _status(String html) {
    for (final m in _summaryBlock.allMatches(html)) {
      final heading = _clean(m.group(1)!).toLowerCase();
      if (heading.contains('status') ||
          heading.contains('tình trạng') ||
          heading.contains('trạng thái')) {
        return _clean(m.group(2)!);
      }
    }
    return '';
  }

  static String _authorSlug(String html) {
    final m = RegExp(
      r'(?:manga-author|tac-gia|tacgia)/([^"/]+)/',
    ).firstMatch(html);
    return m?.group(1) ?? '';
  }
}
