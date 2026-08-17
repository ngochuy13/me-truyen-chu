import '../../json.dart';

/// Cào HTML của **Truyện Đọc** (`truyendoc.vn`) ra `JsonMap`.
///
/// WordPress render server. Id truyện là **slug**; id chương là
/// `{slug}/{chapterSlug}` (chapterSlug như `chuong-1-ten-chuong`). Index chương
/// rút từ `chuong-N` trong chapter slug.
///
/// Cấu trúc chính:
/// - Danh sách (homepage): `<ul class="book-list"><li><a href="/truyen/{slug}/">`
///   kèm `<img>` bìa + `<span class="book-name">`.
/// - Detail `/truyen/{slug}/`: `.book-info-left` (poster/tác giả/thể loại/trạng
///   thái), `.book-info-right` (tên + synopsis), `.chapter-list` (chương).
/// - Chương `/xem/{slug}/{chapter}/`: nội dung `.post__detail__cnt` với `<p>`,
///   nav `previous-post-link` / `next-post-link`.
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống — mọi hàm trả rỗng.
class TruyenDocParser {
  const TruyenDocParser();

  // ------------------------------------------------------------ Danh sách

  static final RegExp _homeItem = RegExp(
    r'<ul class="book-list">(.*?)</ul>',
    dotAll: true,
  );
  static final RegExp _homeLink = RegExp(
    r'<a href="https://[^"]*/truyen/([^"/]+)/">'
    r'\s*<img src="([^"]+)"[^>]*>\s*<span class="book-name">(.*?)</span>',
    dotAll: true,
  );

  /// Mục truyện từ homepage — chỉ có tên + bìa + id (slug).
  List<JsonMap> homeStories(String html) {
    final box = _homeItem.firstMatch(html)?.group(1) ?? html;
    return [
      for (final m in _homeLink.allMatches(box))
        {'id': m.group(1), 'name': _clean(m.group(3)!), 'cover': m.group(2)},
    ];
  }

  // ------------------------------------------------------------ Chi tiết

  /// Trang tác giả load qua JS (SSR rỗng) nên không map authorId — chỉ giữ tên.
  static final RegExp _infoAuthor = RegExp(
    r'<strong>Tác giả:</strong>\s*<a href="[^"]*">(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _infoStatus = RegExp(
    r'<strong>Trạng thái:</strong>\s*([^<]+)',
  );
  static final RegExp _infoRight = RegExp(
    r'<div class="book-info-right[^"]*">(.*?)</div>\s*</div>',
    dotAll: true,
  );
  static final RegExp _thumb = RegExp(
    r'<div class="book-thumb">\s*<img src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _chapterLi = RegExp(
    r'<li><a href="https://[^"]*/xem/([^"/]+)/([^"/]+)/"[^>]*title="(.*?)">.*?</a>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/truyen/{slug}/` — gồm cả danh sách chương.
  JsonMap story(String html, {required String fallbackId}) {
    final author = _infoAuthor.firstMatch(html);
    final genres = [
      // Vùng "Thể loại:" đến "<strong>" kế tiếp — bóc link /the-loai/{slug}.
      for (final m in RegExp(r'/the-loai/([^"/]+)').allMatches(
        RegExp(r'<strong>Thể loại:</strong>(.*?)(?=<strong>|</div>)', dotAll: true)
                .firstMatch(html)
                ?.group(1) ??
            '',
      ))
        m.group(1)!,
    ];
    return {
      'id': fallbackId,
      'name': _name(html),
      'author': author != null ? _clean(author.group(1)!) : '',
      'authorId': '',
      'status': _clean(_infoStatus.firstMatch(html)?.group(1) ?? ''),
      'genres': genres,
      'latest': _chapterLi.allMatches(html).length,
      'cover': _thumb.firstMatch(html)?.group(1) ?? '',
      'synopsis': _synopsis(html),
    };
  }

  /// Danh sách chương (1 trang detail) — id `{slug}/{chapterSlug}`.
  List<JsonMap> chapters(String html, {required String storyId}) => [
    for (final m in _chapterLi.allMatches(html))
      {
        'id': '${m.group(1)}/${m.group(2)}',
        'name': _clean(m.group(3)!),
        'index': _chapterIndex(m.group(2)!),
      },
  ];

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div class="post__detail__cnt[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true);
  static final RegExp _prev = RegExp(r'<a[^>]*href="([^"]+)"[^>]*rel="prev"');
  static final RegExp _next = RegExp(r'<a[^>]*href="([^"]+)"[^>]*rel="next"');

  /// Nội dung chương từ trang `/xem/{slug}/{chapter}/`.
  JsonMap chapterContent(String html, {required String storyId}) {
    final box = _contentBox.firstMatch(html);
    final paragraphs = box == null
        ? const <String>[]
        : [
            for (final p in _paragraph.allMatches(box.group(1)!))
              _unescape(_clean(p.group(1)!)),
          ];
    return {
      'id': '',
      'name': _chapterTitle(html),
      'index': 0,
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': _navId(_prev.firstMatch(html)?.group(1)),
      'next_id': _navId(_next.firstMatch(html)?.group(1)),
    };
  }

  // ------------------------------------------------- Tiện ích

  /// Từ id chương `{slug}/{chapterSlug}` tách chapterSlug để dựng URL đọc.
  static String chapterSlugOf(String id) {
    final parts = id.split('/');
    return parts.length > 1 ? parts.sublist(1).join('/') : '';
  }

  static String? _navId(String? path) {
    if (path == null || !path.contains('/xem/')) return null;
    final m = RegExp(r'/xem/([^/]+)/([^/]+)/').firstMatch(path);
    return m == null ? null : '${m.group(1)}/${m.group(2)}';
  }

  static int _chapterIndex(String chapterSlug) {
    final m = RegExp(r'chuong-(\d+)').firstMatch(chapterSlug);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String _name(String html) {
    // Tên truyện thật nằm ở `.book-name` (H1 "THÔNG TIN TRUYỆN" là tiêu đề trang).
    final bn = RegExp(r'class="book-name">(.*?)</div>', dotAll: true)
        .firstMatch(html);
    return bn == null ? '' : _clean(bn.group(1)!);
  }

  static String _synopsis(String html) {
    final right = _infoRight.firstMatch(html)?.group(1);
    if (right == null) return '';
    final b = RegExp(r'<b>(.*?)</b>', dotAll: true).firstMatch(right);
    if (b != null) return _clean(b.group(1)!);
    // Không có <b> → lấy text thu gọn trong book-info-right.
    return _clean(right);
  }

  static String _chapterTitle(String html) {
    final h1 = RegExp(r'<h1 class="book-title">(.*?)</h1>', dotAll: true)
        .firstMatch(html);
    return h1 == null ? '' : _clean(h1.group(1)!);
  }

  static String _clean(String raw) =>
      raw.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Giải mã HTML entities phổ biến (WordPress dùng `&#8211;`...).
  static String _unescape(String s) => s
      .replaceAll('&#8211;', '–')
      .replaceAll('&#8212;', '—')
      .replaceAll('&#8220;', '“')
      .replaceAll('&#8221;', '”')
      .replaceAll('&#8216;', '‘')
      .replaceAll('&#8217;', '’')
      .replaceAll('&#8230;', '…');
}
