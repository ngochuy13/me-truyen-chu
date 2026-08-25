import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **ztruyen.vn** (`ztruyen.vn`, WordPress theme `truyenbiz`)
/// ra `JsonMap`.
///
/// Hai khuôn danh sách khác nhau:
/// - Home `/?paged=` (và mọi trang liệt kê không-phải-thể-loại): thẻ
///   `a.story-card-item` — title `.story-title-main a`, ảnh `img` trong cùng
///   thẻ, lượt xem `.info-overlay`, chương mới `.latest-chap-grid`.
/// - Trang thể loại term phẳng (`/{genre}/`): mỗi bài `hentry` — title
///   `h3.card-title a.uk-link-reset`, ảnh `img`, tác giả `span.author a`,
///   giá trị lượt xem `.stat` đầu tiên.
///
/// Chi tiết: `.meta-value` (`Thể loại`, `Tác giả`, `Lượt xem`, `Trạng thái`),
/// mô tả `#story-desc`, id chương ajax `#chap-section[data-post]` + config
/// `var StoryAjax = {...}` (url/nonce/storyId). Danh sách chương đầy đủ đến từ
/// ajax `theme_get_chaps` — data html là `.chap-item > a.chap-link`.
///
/// Nội dung chương: prose bên trong `#chap-content-box` (các thẻ `<p>`).
class ZtruyenParser {
  const ZtruyenParser();

  // ------------------------------------------------------------ Danh sách

  /// Thẻ truyện trên home `/?paged=` — mốc `a.story-card-item` (ảnh + overlay
  /// lượt xem); class title nằm ngoài anchor, trong cùng khối `<li>`.
  static final RegExp _homeCard = RegExp(
    r'<a href="([^"]*)" class="[^"]*story-card-item[^"]*">(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _homeTitle = RegExp(
    r'<h3 class="story-title-main"><a href="([^"]*)">(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _homeImg = RegExp(r'<img[^>]*src="([^"]+)"');
  static final RegExp _homeTeaser = RegExp(
    r'<a class="latest-chap-grid[^"]*" href="([^"]*)">',
  );
  static final RegExp _homeViews = RegExp(
    r'<i class="fa-solid fa-eye"></i>\s*([0-9][0-9.,]*)',
  );

  /// Thẻ truyện trên trang thể loại term phẳng — khuôn bài `hentry`, để dựa
  /// vào `h3.card-title a.uk-link-reset` làm mốc.
  static final RegExp _genreCard = RegExp(
    r'<h3 class="uk-margin-small-bottom card-title">\s*<a class="uk-link-reset" href="([^"]*)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genreAuthor = RegExp(
    r'<span class="author"><a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genreViews = RegExp(
    r'<span class="stat">\s*<i[^>]*fa-eye[^>]*></i>\s*([0-9][0-9.,]*)',
  );

  /// Danh sách truyện từ trang bất kỳ — ưu tiên khuôn thể loại (có tác giả),
  /// fallback khuôn home.
  List<JsonMap> stories(String html) {
    final genreBlocks = _collectGenreBlocks(html);
    if (genreBlocks.isNotEmpty) return genreBlocks;
    return _homeStories(html);
  }

  /// Home `/?paged=` — title là sibling của ảnh, nên cắt nguyên khối `<li>`.
  List<JsonMap> _homeStories(String html) {
    final rows = _homeCard.allMatches(html).toList();
    if (rows.isEmpty) return const [];
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final card in rows) {
      final block = _liBlock(html, card.start);
      final img = _homeImg.firstMatch(card.group(2)!)?.group(1) ?? '';
      final teaser = _homeTeaser.firstMatch(block)?.group(1) ?? '';
      final slug = _slugOf(teaser.isNotEmpty ? teaser : card.group(1)!);
      if (slug.isEmpty || !seen.add(slug)) continue;
      final name = HtmlText.strip(_homeTitle.firstMatch(block)?.group(2) ?? '');
      if (name.isEmpty) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': name,
        'author': '',
        'status': '',
        'cover': img,
        'viewCount': _views(
          _homeViews.firstMatch(card.group(2)!)?.group(1) ?? '',
        ),
        'latest': _chapterIndex(teaser),
      });
    }
    return out;
  }

  /// Cắt vùng khối `<li>` chứa mốc [at] — kết thúc tại `</li>` kế tiếp.
  static String _liBlock(String html, int at) {
    final start = html.lastIndexOf('<li', at);
    final from = start >= 0 ? start : at;
    final endTag = html.indexOf('</li>', from);
    final end = endTag >= 0 ? endTag : html.length;
    return html.substring(from, end);
  }

  /// Phiên bản dựa trên `hentry` của trang thể loại — gom ảnh/tên/tác giả/
  /// lượt xem quanh mốc title.
  List<JsonMap> _collectGenreBlocks(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _genreCard.allMatches(html)) {
      final href = m.group(1)!;
      final slug = _slugOf(href);
      if (slug.isEmpty || !seen.add(slug)) continue;
      final post = _postBlock(html, m.start);
      final name = HtmlText.strip(m.group(2)!);
      if (name.isEmpty) continue;
      out.add({
        'id': slug,
        'slug': slug,
        'name': name,
        'author': HtmlText.strip(
          _genreAuthor.firstMatch(post)?.group(1) ?? '',
        ).replaceAll(RegExp(r'<[^>]+>'), '').trim(),
        'status': '',
        'cover': _imgIn(post),
        'viewCount': _views(_genreViews.firstMatch(post)?.group(1) ?? ''),
      });
    }
    return out;
  }

  /// Cắt vùng bài `hentry` chứa mốc [at] — kết thúc tại `</article>` kế tiếp.
  static String _postBlock(String html, int at) {
    final start = html.lastIndexOf('<article', at);
    final from = start >= 0 ? start : at;
    final endTag = html.indexOf('</article>', from);
    final end = endTag >= 0 ? endTag : html.length;
    return html.substring(from, end);
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailTitle = RegExp(
    r'<h1[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _detailDesc = RegExp(
    r'<div class="desc-inner clamp" id="story-desc">(.*?)</div>',
    dotAll: true,
  );

  /// Cặp `.meta-label` / `.meta-value` — chứa Thể loại/Tác giả/Lượt xem/
  /// Trạng thái.
  static final RegExp _meta = RegExp(
    r'<span class="meta-label">([^<]+)</span>\s*<span class="meta-value[^"]*">(.*?)</span>',
    dotAll: true,
  );

  /// Thể loại trong ô `.meta-value` của "Thể loại" — các chip
  /// `<a class="chip chip-outline" href=".../ngon-tinh/">Ngôn Tình</a>`.
  static final RegExp _genreChip = RegExp(
    r'<a class="chip chip-outline" href="[^"]*">(.*?)</a>',
    dotAll: true,
  );

  JsonMap story(String html, {required String id}) {
    final metas = <String, String>{};
    final rawMetas = <String, String>{};
    for (final m in _meta.allMatches(html)) {
      final key = HtmlText.strip(m.group(1)!);
      final val = HtmlText.strip(m.group(2)!);
      if (key.isEmpty || val.isEmpty) continue;
      // Giữ bản raw (còn thẻ) của ô "Thể loại" để bóc chip.
      rawMetas[key] = m.group(2)!;
      metas[key] = val;
    }
    final title = HtmlText.strip(_detailTitle.firstMatch(html)?.group(1) ?? '');
    if (title.isEmpty && metas['Tác giả'] == null) {
      return {'id': id, 'name': ''};
    }
    // Thể loại phải bóc từ bản raw (chip-outline), bản đã strip mất thẻ rồi.
    final genreMeta = rawMetas['Thể loại'] ?? '';
    final genres = [
      for (final m in _genreChip.allMatches(genreMeta))
        HtmlText.strip(m.group(1)!),
    ]..removeWhere((g) => g.isEmpty);
    return {
      'id': id,
      'slug': id,
      'name': title,
      'author': metas['Tác giả'] ?? '',
      'genres': genres,
      'status': _status(metas['Trạng thái'] ?? ''),
      'viewCount': _views(metas['Lượt xem'] ?? ''),
      'synopsis': HtmlText.strip(_detailDesc.firstMatch(html)?.group(1) ?? ''),
    };
  }

  // --------------------------------------------------------------- Chương

  /// Cấu hình ajax `var StoryAjax = {...}` lấy từ trang chi tiết.
  static final RegExp _storyAjax = RegExp(
    r'var StoryAjax = \{"url":"([^"]*)","nonce":"([^"]*)","perPage":"(\d+)","storyId":"(\d+)"',
  );

  /// id bài (post_id) của truyện — `#chap-section[data-post="12345"]`.
  static final RegExp _postId = RegExp(r'data-post="(\d+)"');

  /// Đọc id bài + nonce cho ajax danh sách chương.
  Map<String, String> chapterSetup(String html) {
    final post = _postId.firstMatch(html)?.group(1) ?? '';
    final ajax = _storyAjax.firstMatch(html);
    return {
      'postId': post,
      'nonce': ajax?.group(2) ?? '',
      'ajaxUrl': ajax?.group(1) ?? '',
    };
  }

  /// Data html của ajax `theme_get_chaps` — các `.chap-item > a.chap-link`.
  static final RegExp _chapAjax = RegExp(
    r'<a class="chap-link" href="([^"]*)">(.*?)</a>',
    dotAll: true,
  );

  /// Chuyển chuỗi HTML ajax danh sách chương sang [JsonMap] chương.
  List<JsonMap> ajaxChapters(String html, {required String bookSlug}) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _chapAjax.allMatches(html)) {
      final id = m.group(1)!;
      final n = _chapterIndex(id);
      if (n == 0 || !seen.add('$n:${m.group(2)!}')) continue;
      out.add({
        'id': id,
        'name': _chapterName(HtmlText.strip(m.group(2)!)),
        'index': n,
      });
    }
    // Ajax trả theo thứ tự DESC (mới nhất trước); mapper sort lại tăng dần.
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentBox = RegExp(
    r'<div id="chap-content-box"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) => {
    'id': id,
    'name': 'Chương ${_chapterIndex(id)}',
    'index': _chapterIndex(id),
    'prev_id': null,
    'next_id': null,
    'paragraphs': [
      for (final p in HtmlText.paragraphs(
        _contentBox.firstMatch(html)?.group(1) ?? '',
      ))
        p.trim(),
    ]..removeWhere((p) => p.isEmpty),
  };

  // ------------------------------------------------------------ Thể loại

  /// Menu thể loại ở home nằm trong container `ul.uk-nav
  /// uk-navbar-dropdown-nav` — quét riêng vùng đó để khỏi lẫn story card /
  /// link trạng thái (danh sách thật dùng term phẳng `/{slug}/`).
  static final RegExp _dropdown = RegExp(
    r'<ul class="uk-nav uk-navbar-dropdown-nav">(.*?)</ul>',
    dotAll: true,
  );
  static final RegExp _navGenre = RegExp(
    r'<a href="https://ztruyen\.vn/([a-z0-9-]+)/">(.*?)</a>',
    dotAll: true,
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    final out = <JsonMap>[];
    for (final m in _dropdown.allMatches(html)) {
      for (final g in _navGenre.allMatches(m.group(1)!)) {
        final slug = g.group(1)!;
        final name = HtmlText.strip(g.group(2)!);
        if (name.isEmpty || !seen.add(slug)) continue;
        out.add({'id': slug, 'slug': slug, 'name': name});
      }
    }
    return out;
  }

  // ------------------------------------------------------- Search (HTML)

  /// Kết quả tìm kiếm `/?s=` của WordPress dùng khuôn `hentry` như thể loại.
  List<JsonMap> searchResults(String html) => _collectGenreBlocks(html);

  // ------------------------------------------------------------- Tiện ích

  /// Slug từ URL — lấy đoạn path cuối (bỏ `/chuong-{n}` nếu có).
  static String _slugOf(String url) {
    final segments = url
        .split('/')
        .where((s) => s.isNotEmpty && s != 'https:' && s != 'http:')
        .toList();
    if (segments.isEmpty) return '';
    var last = segments.last;
    // Trang thể loại /the-loai/{slug}/: lấy slug.
    if (segments.length >= 2 && segments[segments.length - 2] == 'the-loai') {
      return segments.last;
    }
    // Chương `{slug}-chuong-{n}-...`: cắt phần `-chuong-` trở đi.
    final ci = last.indexOf('-chuong-');
    if (ci > 0) last = last.substring(0, ci);
    return last.toLowerCase();
  }

  static final RegExp _chapterDigits = RegExp(r'chuong-(\d+)');

  static int _chapterIndex(String urlOrText) {
    final m = _chapterDigits.firstMatch(urlOrText);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  /// Tên chương — text dạng `Chương 103:  Ngoại truyện: ...`, bỏ tiền tố
  /// `Chương {n}` (thường kèm phần `: Tên`).
  static final RegExp _chapterTitle = RegExp(
    r'Chương\s+\d+\s*:?\s*(.*)',
    dotAll: true,
  );

  static String _chapterName(String raw) {
    final m = _chapterTitle.firstMatch(raw);
    if (m == null) return raw;
    final rest = m.group(1)?.trim() ?? '';
    return rest.isEmpty ? raw : rest;
  }

  /// Ảnh đầu tiên trong một khối (thẻ `<img src="...">`).
  static String _imgIn(String block) =>
      RegExp(r'<img[^>]*src="([^"]+)"').firstMatch(block)?.group(1) ?? '';

  /// Bóc chữ số từ chuỗi có dấu phân tách (`4,7K`, `349`).
  static int _views(String raw) {
    if (raw.isEmpty) return 0;
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    return int.tryParse(digits) ?? 0;
  }

  static String _status(String raw) =>
      raw.toLowerCase().contains('cập nhật') ? 'Đang ra' : raw.trim();
}
