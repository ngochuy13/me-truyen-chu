import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **truyenhub.net** ra `JsonMap`.
///
/// Laravel SSR, thẻ tự dựng. Id truyện là **slug**; id chương là
/// `{slug}/chuong-{n}`. Bìa site trả URL đầy đủ (host bất kỳ: `googleusercontent`
/// hay `static.truyenfull.live`) nên giữ nguyên.
class TruyenHubParser {
  const TruyenHubParser();

  // ------------------------------------------------------------ Danh sách

  /// Mỗi thẻ `div.novel-list-card` là một mục truyện.
  static final RegExp _card = RegExp(
    r'<div class="[^"]*\bnovel-list-card\b[^"]*"[^>]*>(.*?)'
    r'(?=<div class="col-12 col-md-6"|$)',
    dotAll: true,
  );
  static final RegExp _cardId = RegExp(
    r'href="https://truyenhub\.net/truyen/([a-z0-9-]+)"',
  );
  static final RegExp _cardName = RegExp(
    r'<a href="https://truyenhub\.net/truyen/[a-z0-9-]+"[^>]*'
    r'class="[^"]*\bfw-bold\b[^"]*"[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _cardAuthor = RegExp(
    r'<a href="/truyen-tac-gia/[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _cardCover = RegExp(
    r'<img[^>]*class="[^"]*\bnovel-list-img\b[^"]*"[^>]*src="([^"]+)"'
    r'|<img[^>]*src="([^"]+)"[^>]*class="[^"]*\bnovel-list-img\b[^"]*"',
    dotAll: true,
  );
  static final RegExp _cardBadges = RegExp(
    r'<span class="badge bg-[^"]*"[^>]*>(.*?)</span>',
    dotAll: true,
  );

  /// Mục truyện từ trang `/danh-sach` / thể loại (đồng nhất `novel-list-card`).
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
    final id = _cardId.firstMatch(block)?.group(1);
    if (id == null) return const {};
    final name = _group(_cardName.firstMatch(block));
    if (name.isEmpty) return const {};

    // Badge theo vị trí trong thẻ: [0] = "N chương", [1] = trạng thái.
    final badges = _cardBadges
        .allMatches(block)
        .map((m) => HtmlText.strip(m.group(1)!))
        .toList();
    final chapters = badges.isEmpty
        ? 0
        : int.tryParse(RegExp(r'\d+').firstMatch(badges[0])?.group(0) ?? '') ??
              0;

    return {
      'id': id,
      'slug': id,
      'name': name,
      'cover':
          _cardCover.firstMatch(block)?.group(1) ??
          _cardCover.firstMatch(block)?.group(2) ??
          '',
      'author': _cardAuthor.firstMatch(block) == null
          ? ''
          : HtmlText.strip(_cardAuthor.firstMatch(block)!.group(1)!),
      'status': badges.length >= 2 ? badges[1] : '',
      'latest': 0,
      'chapters': chapters,
    };
  }

  // ------------------------------------------------------------ Chi tiết

  static final RegExp _detailName = RegExp(
    r'<h1[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _authorInfo = RegExp(
    r'Tác giả:</b>\s*<a[^>]*title="[^"]*"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _statusInfo = RegExp(
    r'Trạng thái:</b>[^<]*<span[^>]*>(.*?)</span>',
    dotAll: true,
  );

  /// `Độ dài: <span class="fw-bold">3764</span> Chương` — có `</span>` giữa
  /// số và chữ "Chương".
  static final RegExp _chapterCountInfo = RegExp(
    r'Độ dài:</b>\s*<span[^>]*>\s*([\d.]+)\s*</span>\s*Chương',
    dotAll: true,
  );
  static final RegExp _detailCover = RegExp(
    r'<img[^>]*class="[^"]*\bnovel-cover-img\b[^"]*"[^>]*src="([^"]+)"'
    r'|<img[^>]*src="([^"]+)"[^>]*class="[^"]*\bnovel-cover-img\b[^"]*"',
    dotAll: true,
  );
  static final RegExp _genreInfo = RegExp(
    r'<a href="/([a-z0-9-]+)"[^>]*class="[^"]*genre-link[^"]*"[^>]*title="Thể loại: ([^"]*)"',
    dotAll: true,
  );

  /// `#desc` là bài SEO tự động — phần giới thiệu thật là **khối cuối**
  /// `div.bg-light.rounded-3.p-3.mb-3` (ngắt dòng bằng `<br>`).
  static final RegExp _synopsisBlock = RegExp(
    r'<div class="bg-light rounded-3 p-3 mb-3"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/truyen/{slug}/`.
  JsonMap story(String html, {required String id}) {
    final count = _chapterCountInfo.firstMatch(html);
    final synopsis = _synopsisBlock
        .allMatches(html)
        .map((m) => m.group(1)!)
        .toList();
    return {
      'id': id,
      'slug': id,
      'name': _group(_detailName.firstMatch(html)),
      'author': _authorInfo.firstMatch(html) == null
          ? ''
          : HtmlText.strip(_authorInfo.firstMatch(html)!.group(1)!),
      'author_id': '',
      'cover':
          _detailCover.firstMatch(html)?.group(1) ??
          _detailCover.firstMatch(html)?.group(2) ??
          '',
      'status': _group(_statusInfo.firstMatch(html)),
      'genres': _genreInfo
          .allMatches(html)
          .map((m) => HtmlText.strip(m.group(2)!))
          .toSet()
          .toList(),
      'chapters': count == null
          ? 0
          : int.tryParse(count.group(1)!.replaceAll('.', '')) ?? 0,
      'synopsis': synopsis.isEmpty
          ? ''
          : HtmlText.paragraphs(synopsis.last).join('\n'),
    };
  }

  // ------------------------------------------------- Danh sách chương

  /// Chương trong trang chi tiết (đầy đủ) — `a[href=.../chuong-N]` với
  /// `data-title="... - chương N: tên"` (tên sạch).
  static final RegExp _chapterLink = RegExp(
    r'<a href="https://truyenhub\.net/truyen/([a-z0-9-]+)/chuong-(\d+)"[^>]*'
    r'data-title="([^"]*)"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  /// Danh sách chương từ trang chi tiết (đầy đủ).
  List<JsonMap> chapters(String html) => [
    for (final m in _chapterLink.allMatches(html))
      {
        'id': '${m.group(1)}/chuong-${m.group(2)}',
        'index': int.tryParse(m.group(2)!) ?? 0,
        'name': _chapterName(m.group(3) ?? ''),
      },
  ];

  /// Rút tên chương từ `data-title` (vd `vũ luyện điên phong - chương 2: gặp
  /// ngõ cụt không quay đầu` -> `Chương 2: Gặp ngõ cụt không quay đầu`).
  static String _chapterName(String raw) {
    final s = HtmlText.strip(raw);
    final i = s.indexOf('chương');
    if (i < 0) return s;
    final name = s.substring(i);
    if (name.isEmpty) return s;
    return name[0].toUpperCase() + name.substring(1);
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung nằm trong `#chapter-content` rồi tới `</article>` (không có
  /// `chapter-nav` ở gần).
  static final RegExp _contentRegion = RegExp(
    r'id="chapter-content"[^>]*>\s*<article[^>]*>(.*?)</article>',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(r'<title>([^<]*)</title>');

  /// Link điều hướng có `href=.../chuong-N` + `aria-label` (link đọc nhanh
  /// `rd-btn`/liên kết chữ không có `aria-label` nên bị loại tự nhiên).
  static final RegExp _navHref = RegExp(
    r'<a[^>]*href="(https://truyenhub\.net/truyen/[a-z0-9-]+/chuong-(\d+))"[^>]*'
    r'aria-label="Chương (?:trước|sau)"',
    dotAll: true,
  );

  /// Nội dung chương từ trang `/truyen/{slug}/chuong-{n}`.
  ///
  /// Nội dung thật nằm trong `article.chapter-content`, ngắt dòng bằng `<br>` —
  /// đọc khối rồi để [HtmlText.paragraphs] tách. Prev/next tìm qua
  /// `a.btn-chapter-nav` + `aria-label` (link chương 1 không có href nên bỏ qua).
  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    final current = _indexFromId(id);
    final slug = id.split('/').first;
    return {
      'id': id,
      'index': current,
      'name': _chapterTitle.firstMatch(html)?.group(1) ?? '',
      'book_id': slug,
      'prev_id': _navId(html, slug, current - 1),
      'next_id': _navId(html, slug, current + 1),
      'paragraphs': region == null
          ? const <String>[]
          : HtmlText.paragraphs(region.group(1)!),
    };
  }

  /// Tìm link chương chính xác `target` trong các nút điều hướng.
  String? _navId(String html, String slug, int target) {
    if (target < 1) return null;
    for (final m in _navHref.allMatches(html)) {
      final n = int.tryParse(m.group(2) ?? '');
      if (n == target) return '$slug/chuong-$n';
    }
    return null;
  }

  // ------------------------------------------------------------ Thể loại

  /// Thể loại từ menu dropdown / trang `/the-loai`:
  /// `<a class="dropdown-item..." href="/{slug}"><i ...></i>{Tên}</a>`.
  static final RegExp _catLink = RegExp(
    r'<a class="dropdown-item[^"]*"[^>]*href="/([a-z0-9-]+)"[^>]*>'
    r'\s*<i[^>]*></i>\s*([^<]+)',
    dotAll: true,
  );

  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _catLink.allMatches(html)) {
      final id = m.group(1)!;
      // Bỏ mục điều hướng (luật riêng, slug dài) và slug quá dài.
      if (id.length > 30 || id == 'danh-sach' || id == 'bang-xep-hang') {
        continue;
      }
      final name = HtmlText.strip(m.group(2)!);
      if (name.isEmpty) continue;
      seen.putIfAbsent(id, () => {'id': id, 'name': name});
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
