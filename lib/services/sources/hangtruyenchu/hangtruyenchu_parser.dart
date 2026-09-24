import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Hãng/Tiệm Truyện Chữ** (`hangtruyenchu.com`) ra `JsonMap`.
///
/// Site render HTML phía server với id **số**, không có API đọc — bám vào class
/// ổn định (`.story-item`, `.chapter-content`, `.chapter-item-link`...) thay vì
/// inline style (style đổi theo giao diện).
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng trống — mọi hàm phải chịu được
/// "HTML hợp lệ nhưng không có dữ liệu cần" -> trả rỗng thay vì ném lỗi.
class HangTruyenChuParser {
  const HangTruyenChuParser();

  static final RegExp _itemBlock = RegExp(
    r'<div class="story-item".*?(?=<div class="story-item"|$)',
    dotAll: true,
  );
  static final RegExp _title = RegExp(
    r'<a href="/truyen/(\d+)" class="story-title[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _meta = RegExp(
    r'<span[^>]*>\s*<i class="fa[^"]*"></i>\s*([^<]+)</span>',
  );
  static final RegExp _desc = RegExp(
    r'<div class="story-desc[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _status = RegExp(
    r'<span class="tag-pill[^"]*text-success[^"]*"[^>]*>\s*([^<]+?)\s*</span>',
  );
  static final RegExp _authorLink = RegExp(
    r'<a href="/tac-gia/([^"]+)" class="tag-pill"[^>]*>\s*<i[^>]*></i>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _genreLink = RegExp(
    r'<a href="/danh-sach\?cat=([^"]+)" class="tag-pill[^"]*"[^>]*>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _stat = RegExp(
    r'<div class="stat-val[^"]*">\s*(\d+)\s*</div>\s*<div class="stat-label">\s*([^<]+?)\s*</div>',
  );
  static final RegExp _chapterLink = RegExp(
    // class nằm sau href trên dòng khác (nhiều khoảng trắng) -> cho `[^>]*`.
    r'<a href="/doc-truyen/(\d+)/chuong/(\d+)"[^>]*class="chapter-item-link[^"]*"[^>]*>\s*([^<]+?)\s*</a>',
    dotAll: true,
  );
  static final RegExp _chapterContent = RegExp(
    r'<div class="chapter-content[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(r'<p>(.*?)</p>', dotAll: true);
  static final RegExp _prev = RegExp(
    r'<a[^>]*href="(/doc-truyen/[^"]+)"[^>]*class="chapter-nav-btn btn-prev-chap"',
  );
  static final RegExp _next = RegExp(
    r'<a[^>]*href="(/doc-truyen/[^"]+)"[^>]*class="chapter-nav-btn btn-next-chap"',
  );
  static final RegExp _genreNav = RegExp(
    r'<a class="dropdown-item" href="/danh-sach\?cat=([^"]+)"[^>]*>\s*<i[^>]*></i>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _posterId = RegExp(r'/stories/(\d+)\.jpg');
  static final RegExp _synopsisBlock = RegExp(
    r'<div class="content-text[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  // -------------------------------------------------------------- Danh sách

  /// Mục danh sách từ `#story-list-container` -> nhiều mục đã chuẩn hoá.
  List<JsonMap> stories(String html) {
    final node = html.contains('story-list-container')
        ? html.substring(html.indexOf('story-list-container'))
        : html;
    return [
      for (final block in _itemBlock.allMatches(node))
        _storyItem(block.group(0)!),
    ];
  }

  JsonMap _storyItem(String block) {
    final title = _title.firstMatch(block);
    final metas = _meta
        .allMatches(block)
        .map((m) => _clean(m.group(1)!))
        .toList();
    final chapters = _parseInt(metas.length > 2 ? metas[2] : '');
    return {
      'id': title?.group(1) ?? '',
      'name': _titleText(title?.group(2) ?? ''),
      'author': metas.isNotEmpty ? metas[0] : '',
      'genres': metas.length > 1 ? [metas[1]] : const [],
      'chapters': chapters,
      'latest': chapters,
      'status': metas.length > 3 ? metas[3] : '',
      'synopsis': _clean(_desc.firstMatch(block)?.group(1) ?? ''),
      'cover': _poster(block),
    };
  }

  // --------------------------------------------------------------- Chi tiết

  /// Chi tiết truyện từ trang `/truyen/{id}` — gồm cả danh sách chương.
  JsonMap story(String html, {required String fallbackId}) {
    final title = RegExp(
      r'<span class="align-middle">(.*?)</span>',
    ).firstMatch(html);
    final author = _authorLink.firstMatch(html);
    final genres = [
      for (final m in _genreLink.allMatches(html)) _clean(m.group(2)!),
    ];
    final status = _status.firstMatch(html)?.group(1)?.trim() ?? '';
    final stats = {
      for (final m in _stat.allMatches(html))
        _clean(m.group(2)!): _parseInt(m.group(1)!),
    };
    final uploader = _memberName(html);
    return {
      'id': _posterId.firstMatch(html)?.group(1) ?? fallbackId,
      'name': _clean(title?.group(1) ?? ''),
      'author': author != null ? _clean(author.group(2)!) : '',
      'genres': genres,
      'status': status,
      'views': stats['Lượt xem'] ?? 0,
      'follows': stats['Theo dõi'] ?? 0,
      'synopsis': _synopsis(html),
      'latest': _chapterLink.allMatches(html).length,
      'cover': _poster(html),
      'uploaderName': uploader,
    };
  }

  /// Danh sách chương (đầy đủ, nhúng trong trang chi tiết) — id `{id}/{n}`.
  List<JsonMap> chapters(String html, {required String storyId}) => [
    for (final m in _chapterLink.allMatches(html))
      {
        'id': '$storyId/${m.group(2)}',
        'name': _clean(m.group(3)!),
        'index': _parseInt(m.group(2)!),
      },
  ];

  // ------------------------------------------------------- Nội dung chương

  JsonMap chapterContent(String html, {required String storyId}) {
    final content = _chapterContent.firstMatch(html);
    final paragraphs = content == null
        ? const <String>[]
        : [
            for (final p in _paragraph.allMatches(content.group(1)!))
              _clean(p.group(1)!),
          ];
    return {
      'id': '',
      'name': _chapterTitle(html),
      'index': _chapterIndex(html),
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': _navId(_prev.firstMatch(html)?.group(1)),
      'next_id': _navId(_next.firstMatch(html)?.group(1)),
    };
  }

  // ------------------------------------------------------------ Thể loại

  /// Thể loại từ menu thả xuống trên trang chủ.
  List<JsonMap> categories(String html) => [
    for (final m in _genreNav.allMatches(html))
      {'id': m.group(1), 'name': _clean(m.group(2)!), 'slug': m.group(1)},
  ];

  // ------------------------------------------------------------- Tiện ích

  static String? _navId(String? path) {
    if (path == null) return null;
    final seg = path.split('/');
    if (seg.length < 3) return null;
    final n = RegExp(r'(\d+)$').firstMatch(seg.last)?.group(1);
    return n == null ? null : '${seg[2]}/$n';
  }

  static String _poster(String html) {
    // src có thể đứng trước hoặc sau class — bám theo class trước, rồi tách src.
    final img = RegExp(
      r'<img[^>]*class="story-poster[^"]*"[^>]*>',
    ).firstMatch(html);
    if (img == null) return '';
    return RegExp(r'src="([^"]+)"').firstMatch(img.group(0)!)?.group(1) ?? '';
  }

  /// Bỏ span badge (Convert/Dịch) + tag thẻ HTML trong tên chương/truyện.
  static String _titleText(String raw) {
    final withoutBadge = raw.replaceFirst(
      RegExp(r'<span class="badge[^"]*"[^>]*>.*?</span>', dotAll: true),
      '',
    );
    return _clean(withoutBadge);
  }

  static String _clean(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static int _parseInt(String s) =>
      int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0;

  static String _chapterTitle(String html) {
    final m = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(html);
    return m == null ? '' : _clean(m.group(1)!.split(' - ').first);
  }

  static int _chapterIndex(String html) {
    final all = RegExp(r'/chuong/(\d+)').allMatches(html);
    if (all.isEmpty) return 0;
    return _parseInt(all.last.group(1)!);
  }

  static String _memberName(String html) {
    final m = RegExp(
      r'/nguoi-dang/([^"]+)"[^>]*>\s*([^<]+?)\s*<',
    ).firstMatch(html);
    return m != null ? _clean(m.group(2)!) : '';
  }

  /// Giới thiệu nằm trong `#tab-info > .content-text`, ngắt đoạn bằng `<br>`.
  /// Không có khối đó thì trả rỗng — đừng đoán theo chữ quanh trang, trang thật
  /// có cả `<script>` phía trên nên đoán là nuốt nguyên nửa trang HTML.
  static String _synopsis(String html) {
    final raw = _synopsisBlock.firstMatch(html)?.group(1);
    return raw == null ? '' : HtmlText.paragraphs(raw).join('\n');
  }
}
