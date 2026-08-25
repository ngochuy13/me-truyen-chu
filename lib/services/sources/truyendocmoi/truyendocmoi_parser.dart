import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyendocmoi.com** ra `JsonMap`.
///
/// WordPress + theme riêng `sottheme`, render server thuần. Id truyện là
/// **slug**; id chương là `{slug}/chuong-{n}`.
class TruyenDocMoiParser {
  const TruyenDocMoiParser();

  // ------------------------------------------------------------ Danh sách

  /// Card lướt chung (trang chủ): `a[href=/truyen/{slug}/]` với bìa `img[alt]`
  /// và tên trong `h2/h3` (trang thể loại dùng khuôn khác — [stories] bóc cả
  /// hai khuôn qua link truyện + tên).
  static final RegExp _storyCard = RegExp(
    r'<a href="https://truyendocmoi\.com/truyen/([a-z0-9-]+)/"'
    r'[^>]*>(.*?)(?=<a href="https://truyendocmoi\.com/truyen/[a-z0-9-]+/"|$)',
    dotAll: true,
  );
  static final RegExp _cardTitle = RegExp(
    r'<h[23][^>]*title="([^"]*)"|<h[23][^>]*>(.*?)</h[23]>',
    dotAll: true,
  );
  static final RegExp _cardCover = RegExp(
    r'<img[^>]*src="(https://truyendocmoi\.com/wp-content/uploads/[^"]+)"',
    dotAll: true,
  );
  static final RegExp _cardStatus = RegExp(
    r'FULL|Hoàn thành|Đang cập nhật',
    dotAll: true,
  );

  /// Trên card thể loại có "8 chương" / "Hoàn thành".
  static final RegExp _cardChapters = RegExp(
    r'>\s*(\d+)\s*chương\s*<',
    dotAll: true,
  );

  /// Mục truyện từ một trang danh sách (trang chủ / thể loại).
  List<JsonMap> stories(String html) {
    if (html.length < 200) return const [];
    final out = <JsonMap>[];
    for (final m in _storyCard.allMatches(html)) {
      final s = _story(m.group(2)!);
      if (s.isNotEmpty) {
        out.add({...s, 'id': m.group(1)!, 'slug': m.group(1)!});
      }
    }
    return out;
  }

  JsonMap _story(String block) {
    final t = _cardTitle.firstMatch(block);
    if (t == null) return const {};
    final name = HtmlText.strip(t.group(1) ?? t.group(2) ?? '');
    if (name.isEmpty) return const {};
    final chapters = _cardChapters.firstMatch(block);
    return {
      'name': name,
      'cover': _cardCover.firstMatch(block)?.group(1) ?? '',
      'author': '',
      'status': _cardStatus.firstMatch(block)?.group(0) ?? '',
      'latest': 0,
      'chapters': chapters == null ? 0 : int.tryParse(chapters.group(1)!) ?? 0,
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailName = RegExp(
    r'<h1[^>]*title="([^"]*)"|<h1[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  // Ô thông tin: "Tác giả" | "Số Chương" | "Tình Trạng" — mỗi ô là
  // `p(text)` rồi `p(title=value)`; nhãn và giá trị nằm kề nhau.
  static final RegExp _authorInfo = RegExp(
    r'<p class="text-[^"]*\btext-gray-400[^"]*">\s*Tác giả\s*</p>\s*'
    r'<p[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _statusInfo = RegExp(
    r'<p class="text-[^"]*\btext-gray-400[^"]*">\s*Tình Trạng\s*</p>\s*'
    r'<p[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _chapterCountInfo = RegExp(
    r'<p class="text-[^"]*\btext-gray-400[^"]*">\s*Số Chương\s*</p>\s*'
    r'<p[^>]*title="(\d+)"',
    dotAll: true,
  );
  static final RegExp _detailCover = RegExp(
    r'<img[^>]*src="(https://truyendocmoi\.com/wp-content/uploads/[^"]+)"',
  );
  static final RegExp _genreInfo = RegExp(
    r'<span class="[^"]*">\s*Thể loại:\s*</span>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _genreBadge = RegExp(
    r'<a[^>]*href="https://truyendocmoi\.com/the-loai/[a-z0-9-]+/"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _synopsis = RegExp(
    r'id="story-intro-content"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/truyen/{slug}/`.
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

  /// Chương trong trang chi tiết (đầy đủ) — thẻ `a[href=/truyen/{slug}/chuong-N/]`
  /// với số trong `span` (`7`) và tên "Chương 7".
  static final RegExp _chapterLink = RegExp(
    r'<a href="https://truyendocmoi\.com/truyen/([a-z0-9-]+)/chuong-(\d+)/"'
    r'[^>]*>.*?>\s*(\d+)\s*</span>\s*<span[^>]*>(Chương\s+\d+.*?)</span>',
    dotAll: true,
  );

  /// Danh sách chương từ trang chi tiết (đầy đủ).
  List<JsonMap> chapters(String html) => [
    for (final m in _chapterLink.allMatches(html))
      {
        'id': '${m.group(1)}/chuong-${m.group(2)}',
        'index': int.tryParse(m.group(2)!) ?? 0,
        'name': HtmlText.strip(m.group(4)!),
      },
  ];

  // ------------------------------------------------- Nội dung chương

  static final RegExp _contentRegion = RegExp(
    r'id="chapter-content"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(r'<title>(.*?)</title>');
  static final RegExp _chapNav = RegExp(
    r'href="[^"]*/truyen/[a-z0-9-]+/chuong-([0-9]+)/',
  );

  /// Nội dung chương từ trang `/truyen/{slug}/chuong-{n}/`.
  ///
  /// Nội dung thật là các thẻ `<p>` trong `#chapter-content` — đọc khối rồi để
  /// [HtmlText.paragraphs] tách (giải mã thực thể, bỏ thẻ lồng như `<em>`).
  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    final nav = _chapterNav(html, id);
    return {
      'id': id,
      'index': _indexFromId(id),
      'name': _group(_chapterTitle.firstMatch(html)),
      'book_id': id.split('/').first,
      'prev_id': nav.$1,
      'next_id': nav.$2,
      'paragraphs': region == null
          ? const <String>[]
          : HtmlText.paragraphs(region.group(1)!),
    };
  }

  /// Tìm chương trước/sau từ các link `/chuong-{n}/` có trong trang chương.
  /// Không phụ thuộc nhãn "Chương sau/trước" — cứ tìm n == hiện tại ± 1.
  (String?, String?) _chapterNav(String html, String id) {
    final current = _indexFromId(id);
    final seen = <int>{};
    for (final m in _chapNav.allMatches(html)) {
      seen.add(int.tryParse(m.group(1)!) ?? 0);
    }
    final slug = id.split('/').first;
    final prev = seen.contains(current - 1)
        ? '$slug/chuong-${current - 1}'
        : null;
    final next = seen.contains(current + 1)
        ? '$slug/chuong-${current + 1}'
        : null;
    return (prev, next);
  }

  // ------------------------------------------------------------ Thể loại

  /// Thể loại lấy từ menu "Thể loại" trang chủ (link `/the-loai/{slug}/`).
  static final RegExp _catLink = RegExp(
    r'href="https://truyendocmoi\.com/the-loai/([a-z0-9-]+)/"[^>]*>\s*([^<]+)',
    dotAll: true,
  );

  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _catLink.allMatches(html)) {
      final id = m.group(1)!;
      if (id.length > 30) continue;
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
    final raw = m.group(1) ?? m.group(2) ?? '';
    return multiline
        ? HtmlText.paragraphs(raw).join('\n')
        : HtmlText.strip(raw);
  }
}
