import 'dart:convert';

import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **tieuthuyet.vn** (Laravel) ra `JsonMap`.
///
/// Site dùng bộ class riêng, gần với "truyengirl" — không phải Madara:
/// - Danh sách: `<a class="listtruyen_item" href="/{slug}">` (tên
///   `h3.listtruyen_item_title`, bìa `img` bên trong, trạng thái
///   `.status-badge`, số chương `.moi_meta`).
/// - Chi tiết: `h1.title` + `itemprop="author"`, bìa `img[itemprop=image]`,
///   thể loại `/the-loai/{slug}`, trạng thái `.status-badge`, tóm tắt
///   `div.desc-text`, chương `a.chapter-link` (`/{slug}/chuong-{n}`).
/// - Danh sách chương đầy đủ được phân trang `?page_chapter=N` (15 chương/trang).
/// - Nội dung: `div.chapter-content#dynamic-content` với `<p>`, điều hướng
///   `a#prev_chap` / `a#next_chap`.
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống dữ liệu — mọi hàm trả
/// rỗng, không ném lỗi.
class TieuthuyetParser {
  const TieuthuyetParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _item = RegExp(
    r'<a href="[^"]+" class="listtruyen_item"[^>]*>.*?</a>',
    dotAll: true,
  );
  static final RegExp _itemTitle = RegExp(
    r'<h3 class="listtruyen_item_title"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _itemCover = RegExp(r'<img[^>]*src="([^"]+)"');
  static final RegExp _itemStatus = RegExp(
    r'<span class="status-badge[^"]*"[^>]*>\s*([^<]+)\s*</span>',
  );
  static final RegExp _itemChapters = RegExp(r'(\d+)\s*chương');
  static final RegExp _itemSlug = RegExp(
    r'<a href="https://[^"]*/([a-z0-9-]+)" class="listtruyen_item"',
  );

  List<JsonMap> stories(String html) => [
    for (final m in _item.allMatches(html)) _storyItemOf(m.group(0)!),
  ];

  JsonMap _storyItemOf(String block) {
    final slug = _itemSlug.firstMatch(block)?.group(1) ?? '';
    final chapters = _number(_itemChapters.firstMatch(block)?.group(1));
    return {
      'id': slug,
      'slug': slug,
      'name': _clean(_itemTitle.firstMatch(block)?.group(1) ?? ''),
      'author': '',
      'status': _clean(_itemStatus.firstMatch(block)?.group(1) ?? ''),
      'genres': <String>[],
      'chapters': chapters,
      'latest': chapters,
      'cover': _itemCover.firstMatch(block)?.group(1) ?? '',
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _title = RegExp(
    r'<h1 class="title"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _authorAnchor = RegExp(
    r'<a[^>]*itemprop="author"[^>]*href="[^"]*/tac-gia/([^"/]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _coverImg = RegExp(
    r'<img[^>]*itemprop="image"[^>]*src="([^"]+)"',
  );
  static final RegExp _genreAnchor = RegExp(
    r'<a[^>]*href="[^"]*/the-loai/([a-z0-9-]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _statusBadge = RegExp(
    r'<span class="status-badge[^"]*"[^>]*>\s*([^<]+)\s*</span>',
  );
  static final RegExp _chapterCountTotal = RegExp(r'(\d+)\s*chương');
  static final RegExp _synopsis = RegExp(
    r'<div class="desc-text[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/{slug}` — id là slug.
  JsonMap story(String html, {required String fallbackId}) {
    final title = _title.firstMatch(html);
    if (title == null) return const {};
    final author = _authorAnchor.firstMatch(html);
    final genres = <String>{};
    for (final m in _genreAnchor.allMatches(html)) {
      final name = _clean(m.group(2)!);
      if (name.isNotEmpty) genres.add(name);
    }
    return {
      'id': fallbackId,
      'slug': fallbackId,
      'name': _clean(title.group(1)!),
      'author': author != null ? _clean(author.group(2)!) : '',
      'author_id': author?.group(1) ?? '',
      'status': _clean(_statusBadge.firstMatch(html)?.group(1) ?? ''),
      'genres': genres.toList(),
      'chapters': _number(_chapterCountTotal.firstMatch(html)?.group(1)),
      'cover': _coverImg.firstMatch(html)?.group(1) ?? '',
      'synopsis': _synopsisMulti(_synopsis.firstMatch(html)?.group(1) ?? ''),
      'rating': 0,
    };
  }

  // ------------------------------------------------- danh sách chương

  static final RegExp _chapterLink = RegExp(
    r'<a href="https://[^"]*/[a-z0-9-]+/chuong-(\d+)"[^>]*title="([^"]*)"'
    r'[^>]*class="chapter-link"',
    dotAll: true,
  );

  /// Danh sách chương của trang `/{slug}?page_chapter=N` — id `{slug}/chuong-{n}`.
  List<JsonMap> chapters(String html, {required String storyId}) {
    final seen = <int>{};
    final list = [
      for (final m in _chapterLink.allMatches(html))
        if (seen.add(int.parse(m.group(1)!)))
          {
            'id': '$storyId/chuong-${m.group(1)}',
            'name': _chapterTitle(m.group(2)!),
            'index': int.parse(m.group(1)!),
          },
    ]..sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
    return list;
  }

  // ------------------------------------------------------ Nội dung chương

  /// Nội dung chương nằm trong biến JS `var contentData = {"content":"..."}`
  /// (unescape `\uXXXX`, ngắt đoạn bằng `\r\n`) — div `#dynamic-content` rỗng,
  /// text được bơm vào bằng JS render phía client.
  static final RegExp _contentData = RegExp(
    r'var contentData\s*=\s*(\{.*?\});',
    dotAll: true,
  );
  static final RegExp _navButton = RegExp(
    r'<a[^>]*'
    r'(?:id="(prev_chap|next_chap)"[^>]*href="([^"]+)"|'
    r'href="([^"]+)"[^>]*id="(prev_chap|next_chap)")',
  );
  static final RegExp _titleTag = RegExp(r'<title>(.*?)</title>', dotAll: true);

  /// Nội dung chương từ trang `/{slug}/chuong-{n}`.
  JsonMap chapterContent(String html, {required String storyId}) {
    final paragraphs = _paragraphs(html);
    final nav = {
      for (final m in _navButton.allMatches(html))
        (m.group(1) ?? m.group(4))!: _navId(
          (m.group(2) ?? m.group(3))!,
          storyId,
        ),
    };
    final name = _chapterTitleFromTag(html);
    return {
      'id': '',
      'name': name,
      'index': _indexFrom(html),
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': nav['prev_chap'],
      'next_id': nav['next_chap'],
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreNav = RegExp(
    r'<a[^>]*href="[^"]*/the-loai/([a-z0-9-]+)"[^>]*>\s*([^<]{1,40}?)\s*</a>',
    dotAll: true,
  );

  /// Thể loại từ khối sidebar/menu thể loại trên trang chủ.
  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {'id': m.group(1), 'name': _clean(m.group(2)!), 'slug': m.group(1)},
    ];
  }

  // ------------------------------------------------------------- Tiện ích

  static String bookIdOf(String id) => id.split('/').first;

  static List<String> _synopsisMulti(String raw) => HtmlText.paragraphs(raw);

  static String _chapterTitle(String title) {
    // "Tên truyện - Chương 1: Tiêu đề" -> chỉ giữ phần chương.
    final i = title.indexOf(RegExp(r'[-–]\s*Chương\s'));
    return (i < 0 ? title : title.substring(i + 1))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _chapterTitleFromTag(String html) {
    final m = _titleTag.firstMatch(html);
    if (m == null) return '';
    // "Tên truyện - Chương 1: Tiêu đề | Tiểu Thuyết VN".
    final body = HtmlText.strip(m.group(1)!.split(RegExp(r'\s*\|\s*')).first);
    return _chapterTitle(body);
  }

  static int _indexFrom(String html) {
    final m = RegExp(r'/chuong-(\d+)').firstMatch(html);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String? _navId(String url, String storyId) {
    if (url.isEmpty || url.startsWith('javascript') || url.contains('void')) {
      return null;
    }
    final m = RegExp(r'/([a-z0-9-]+)/chuong-(\d+)$').firstMatch(url);
    if (m == null) return null;
    return '$storyId/chuong-${m.group(2)}';
  }

  static String _clean(String raw) => HtmlText.strip(raw);

  /// Giải mã nội dung chương từ `contentData['content']` rồi cắt theo `\r\n`
  /// thành từng đoạn. Không bóc được thì trả danh sách rỗng (trang lạ).
  static List<String> _paragraphs(String html) {
    final m = _contentData.firstMatch(html);
    if (m == null) return const [];
    final Map<String, dynamic>? json;
    try {
      json = jsonDecode(m.group(1)!) as Map<String, dynamic>?;
    } catch (_) {
      return const [];
    }
    final raw = json?['content']?.toString() ?? '';
    if (raw.isEmpty) return const [];
    return [
      for (final p in raw.split(RegExp(r'\r?\n'))) _clean(p),
    ].where((s) => s.isNotEmpty).toList();
  }

  static int _number(String? s) {
    if (s == null) return 0;
    return int.tryParse(s.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
  }
}
