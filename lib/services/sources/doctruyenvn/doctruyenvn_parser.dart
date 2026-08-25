import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **doctruyenvn.com** ra `JsonMap`.
///
/// Framework site riêng (Bootstrap 5) — không dùng chung engine Madara.
/// Id truyện là **slug**; id chương là `{slug}/chuong-{n}`.
class DocTruyenVnParser {
  const DocTruyenVnParser();

  // ------------------------------------------------------------ Danh sách

  /// Card lướt/lọc: `div.list-group-item` — bìa `img.thumb-img`, tên `h4 a`,
  /// tác giả `a.small.text-muted` ("Tác giả: X"), chương mới nhất `/chuong-{n}`.
  static final RegExp _card = RegExp(
    r'<div class="list-group-item[^"]*">(.*?)(?=<div class="list-group-item[^"]*">|$)',
    dotAll: true,
  );
  static final RegExp _cardName = RegExp(
    r'<a href="https://[^/]*/([a-z0-9-]+)"[^>]*class="text-decoration-none text-dark"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _cardCover = RegExp(
    r'<img[^>]*src="(https://[^"]*storage/story/[^"]+)"[^>]*class="thumb-img"',
    dotAll: true,
  );
  static final RegExp _cardAuthor = RegExp(
    r'class="small text-muted d-block">Tác giả:\s*([^<]*)',
    dotAll: true,
  );
  static final RegExp _cardLatest = RegExp(
    r'href="https://[^/]*/[a-z0-9-]+/chuong-(\d+)"',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách (trang chủ / thể loại).
  List<JsonMap> stories(String html) {
    if (html.length < 200) return const [];
    final out = <JsonMap>[];
    for (final m in _card.allMatches(html)) {
      final s = _story(m.group(1)!);
      if (s.isNotEmpty) out.add(s);
    }
    return out;
  }

  JsonMap _story(String block) {
    final t = _cardName.firstMatch(block);
    if (t == null) return const {};
    final latest = _cardLatest.firstMatch(block);
    return {
      'id': t.group(1)!,
      'slug': t.group(1)!,
      'name': HtmlText.strip(t.group(2)!),
      'cover': _cardCover.firstMatch(block)?.group(1) ?? '',
      'author': _cardAuthor.firstMatch(block) == null
          ? ''
          : HtmlText.strip(_cardAuthor.firstMatch(block)!.group(1)!),
      'latest': latest == null ? 0 : int.tryParse(latest.group(1)!) ?? 0,
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailName = RegExp(
    r'<h1 class="h3 fw-bold mb-3">(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _authorInfo = RegExp(
    r'<strong>Tác giả:</strong>\s*<a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  // Thể loại: theo sau là các `<a ... class="badge ...">Tên</a>`.
  static final RegExp _genreInfo = RegExp(
    r'<strong>Thể loại:</strong>(.*?)</p>',
    dotAll: true,
  );
  static final RegExp _genreBadge = RegExp(
    r'<a[^>]*class="badge[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _statusInfo = RegExp(
    r'<strong>Tình trạng:</strong>\s*<span class="fw-bold">(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _chapterCountInfo = RegExp(
    r'<strong>Số chương:</strong>\s*(\d+)\s*chương',
    dotAll: true,
  );
  static final RegExp _detailCover = RegExp(
    r'<img\s+src="(https://[^"]*storage/story/[^"]+)"',
  );
  static final RegExp _synopsis = RegExp(
    r'id="storyDescription"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/{slug}/` (mang cả cửa sổ chương + phân trang).
  JsonMap story(String html, {required String id}) {
    final count = _chapterCountInfo.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': _group(_detailName.firstMatch(html)),
      'author': _authorInfo.firstMatch(html) == null
          ? ''
          : HtmlText.strip(_authorInfo.firstMatch(html)!.group(1)!),
      'author_id': '',
      'cover': _detailCover.firstMatch(html)?.group(1) ?? '',
      'status': _group(_statusInfo.firstMatch(html)),
      'genres': _genreBlock(html),
      'chapters': count == null ? 0 : int.tryParse(count.group(1)!) ?? 0,
      'synopsis': _group(_synopsis.firstMatch(html), multiline: true),
    };
  }

  List<String> _genreBlock(String html) {
    final m = _genreInfo.firstMatch(html);
    if (m == null) return const [];
    return _genreBadge
        .allMatches(m.group(1)!)
        .map((g) => HtmlText.strip(g.group(1)!))
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList();
  }

  // ------------------------------------------------- Danh sách chương

  /// Chương trong trang chi tiết (cửa sổ 20 chương) — thẻ `a.hover-chapter`
  /// tên "Chương N: ...".
  static final RegExp _chapterLink = RegExp(
    r'<a href="https://doctruyenvn\.com/([a-z0-9-]+)/chuong-(\d+)"'
    r'[^>]*class="[^"]*hover-chapter[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _chapterNum = RegExp(
    r'Chương\s+(\d+)[:\s]*(.*)',
    dotAll: true,
  );

  /// Danh sách chương từ trang chi tiết / phân trang `?page=`.
  List<JsonMap> chapters(String html) {
    final out = <JsonMap>[];
    for (final m in _chapterLink.allMatches(html)) {
      final nameRaw = HtmlText.strip(m.group(3)!);
      final n = _chapterNum.firstMatch(nameRaw);
      out.add({
        'id': '${m.group(1)}/chuong-${m.group(2)}',
        'index': int.tryParse(m.group(2)!) ?? 0,
        'name': n == null
            ? nameRaw
            : 'Chương ${n.group(1)}: ${n.group(2)?.trim()}',
      });
    }
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentRegion = RegExp(
    r'id="chapterContent"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(r'og:title" content="([^"]*)"');

  /// Nội dung chương từ trang `/{slug}/chuong-{n}/`.
  ///
  /// Nội dung thật là các thẻ `<p>` trong `#chapterContent` — đọc khối rồi để
  /// [HtmlText.paragraphs] tách (giải mã thực thể, bỏ thẻ lồng như `<em>`).
  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    return {
      'id': id,
      'index': _indexFromId(id),
      'name': _group(_chapterTitle.firstMatch(html)),
      'book_id': id.split('/').first,
      'prev_id': null,
      'next_id': null,
      'paragraphs': region == null
          ? const <String>[]
          : HtmlText.paragraphs(region.group(1)!),
    };
  }

  // ------------------------------------------------------------ Thể loại

  /// Thể loại lấy từ menu/sidebar trang chủ (link `/the-loai/{slug}/`).
  static final RegExp _catLink = RegExp(
    r'href="https://doctruyenvn\.com/the-loai/([a-z0-9-]+)/"[^>]*>([^<]+)',
  );

  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _catLink.allMatches(html)) {
      final id = m.group(1)!;
      if (id.length > 40) continue; // bỏ link "thể loại truyện" rác
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': HtmlText.strip(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích

  static int _indexFromId(String id) {
    final m = RegExp(r'/chuong-(\d+)$').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String _group(RegExpMatch? m, {bool multiline = false}) {
    if (m == null) return '';
    final raw = m.group(1) ?? '';
    return multiline
        ? HtmlText.paragraphs(raw).join('\n')
        : HtmlText.strip(raw);
  }
}
