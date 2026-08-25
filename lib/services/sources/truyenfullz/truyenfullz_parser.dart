import '../../json.dart';

/// Cào HTML của **TruyenFullz** (`truyenfullz.com`) ra `JsonMap`.
///
/// Site render HTML phía server (Laravel) với id truyện là **slug**. Có **hai
/// khuôn danh sách khác nhau**:
/// - `/tat-ca` & `/the-loai/{slug}`: khuôn `.story-item` (poster, số chương,
///   trạng thái) — **không** có tác giả.
/// - `/tim-kiem`: khuôn `.story-item-list` (poster, tác giả, trạng thái).
///
/// Chi tiết `/truyen/{slug}`:
/// - tên / bìa lấy từ thẻ `<meta property="og:title|image">`,
/// - synopsis thật nằm trong `div.story-detail__top--desc`,
/// - danh sách chương `<li data-chuong="N: ">`,
/// - nội dung chương nằm ở `div.chapter-content > article > p`.
///
/// ⚠️ Trang lạ (soft 404) trả HTML hợp lệ nhưng không có nội dung — mọi hàm
/// chịu được "HTML hợp lệ nhưng không có dữ liệu cần" → trả rỗng.
class TruyenFullzParser {
  const TruyenFullzParser();

  // ------------------------------------------------ Khuôn danh sách /tat-ca

  static final RegExp _gridItem = RegExp(
    r'<div class="story-item">.*?</div>\s*</a>\s*</div>',
    dotAll: true,
  );
  static final RegExp _gridTitle = RegExp(
    r'<h3 class="story-item__name[^"]*"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _gridLink = RegExp(r'/truyen/([^"/]+)');
  static final RegExp _gridCover = RegExp(r'<img[^>]*src="([^"]+)"');
  static final RegExp _gridChapter = RegExp(
    r'badge text-bg-secondary[^>]*>\s*(\d+)',
  );

  // ------------------------------------------------ Khuôn tìm kiếm tim-kiem

  static final RegExp _searchItem = RegExp(
    r'<div class="story-item-list(?:[^"]*)">.*?</div>\s*</div>\s*</div>',
    dotAll: true,
  );
  static final RegExp _searchTitle = RegExp(
    r'class="[^"]*story-item-list__name[^"]*"[^>]*>(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _searchCover = RegExp(
    r'class="[^"]*story-item-list__image[^"]*"[^>]*>\s*<img[^>]*src="([^"]+)"',
    dotAll: true,
  );
  static final RegExp _searchAuthor = RegExp(
    r'<a href="[^"]*/(?:tac-gia|author)/[^"]*"[^>]*class="[^"]*author-name[^"]*"[^>]*>'
    r'(.*?)</a>',
    dotAll: true,
  );

  // ------------------------------------------------- Chi tiết (`/truyen/{slug}`)

  static final RegExp _ogTitle = RegExp(
    r'<meta property="og:title" content="([^"]+)"',
  );
  static final RegExp _ogImage = RegExp(
    r'<meta property="og:image" content="([^"]+)"',
  );
  static final RegExp _topDesc = RegExp(
    r'<div class="story-detail__top--desc[^"]*"[^>]*>(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _infoAuthor = RegExp(
    r'<strong>Tác giả:</strong>\s*<a href="[^"]*/tac-gia/([^"]+)"[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _infoStatus = RegExp(
    r'<strong>Trạng thái:</strong>\s*<span[^>]*>(.*?)</span>',
    dotAll: true,
  );
  static final RegExp _infoChapters = RegExp(
    r'<strong>Số chương đã ra:</strong>\s*<span>(\d+)</span>',
  );
  static final RegExp _topViews = RegExp(r'Lượt xem:\s*<b>\s*([\d.,]+)');
  static final RegExp _rating = RegExp(
    r'<span class="ratingValue">([0-9.]+)</span>',
  );

  // ------------------------------------------------------ Danh sách chương

  static final RegExp _chapterLi = RegExp(
    r'<li data-chuong="(\d+):\s*"[^>]*>\s*'
    r'<a href="[^"]*/truyen/[^"]*/chuong-\d+"[^>]*>(.*?)</a>',
    dotAll: true,
  );

  // ------------------------------------------------- Nội dung chương

  /// Nội dung chương nằm trong `<article>` duy nhất trên trang. Bóc thẳng
  /// article thay vì qua `div.chapter-content` (đầu div có ad `et_ads_chapter_top`
  /// chèn vào, khiến regex bóc đoạn sai).
  static final RegExp _article = RegExp(
    r'<article>(.*?)</article>',
    dotAll: true,
  );
  static final RegExp _paragraph = RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true);
  static final RegExp _navLink = RegExp(
    r'<a[^>]*href="([^"]*)"[^>]*title="(Chương trước|Chương tiếp)"',
  );

  // ---------------------------------------------------------- Thể loại

  static final RegExp _genreNav = RegExp(
    r'<a href="https://[^"]+/the-loai/([^"]+)"[^>]*>\s*([^<]{2,40}?)\s*</a>',
  );

  // -------------------------------------------------------------- Danh sách

  /// Mục danh sách từ khuôn `.story-item` (`/tat-ca`, `/the-loai`).
  List<JsonMap> gridStories(String html) => [
    for (final block in _gridItem.allMatches(html))
      _gridItemOf(block.group(0)!),
  ];

  JsonMap _gridItemOf(String block) {
    final title = _gridTitle.firstMatch(block);
    final link = _gridLink.firstMatch(block);
    final chapter = _gridChapter.firstMatch(block);
    final n = chapter == null ? 0 : int.tryParse(chapter.group(1)!) ?? 0;
    return {
      'id': link?.group(1) ?? '',
      'name': _clean(title?.group(1) ?? ''),
      'author': '',
      'status': _status(block),
      'chapters': n,
      'latest': n,
      'cover': _gridCover.firstMatch(block)?.group(1) ?? '',
    };
  }

  /// Mục danh sách từ khuôn `.story-item-list` (`/tim-kiem`) — giàu hơn.
  List<JsonMap> searchStories(String html) => [
    for (final block in _searchItem.allMatches(html))
      _searchItemOf(block.group(0)!),
  ];

  JsonMap _searchItemOf(String block) {
    final title = _searchTitle.firstMatch(block);
    final link = _gridLink.firstMatch(block);
    final author = _searchAuthor.firstMatch(block);
    return {
      'id': link?.group(1) ?? '',
      'name': _clean(title?.group(1) ?? ''),
      'author': author == null ? '' : _clean(author.group(1)!),
      'status': _status(block),
      'chapters': 0,
      'latest': 0,
      'cover': _searchCover.firstMatch(block)?.group(1) ?? '',
    };
  }

  // ------------------------------------------------------------ Chi tiết

  /// Chi tiết truyện từ trang `/truyen/{slug}` — gồm cả danh sách chương.
  JsonMap story(String html, {required String fallbackId}) {
    final id = _bookSlug(html) ?? fallbackId;
    final genres = _genres(html);
    final author = _infoAuthor.firstMatch(html);
    final views = _topViews.firstMatch(html);
    final rating = _rating.firstMatch(html);
    return {
      'id': id,
      'name': _ogName(html),
      'author': author != null ? _clean(author.group(2)!) : '',
      'authorId': author?.group(1) ?? '',
      'status': _clean(_infoStatus.firstMatch(html)?.group(1) ?? ''),
      'genres': genres,
      'chapters': _int(_infoChapters.firstMatch(html)?.group(1)),
      'latest': _chapterLi.allMatches(html).length,
      'views': _int(views?.group(1)),
      'rating': rating == null ? 0 : double.tryParse(rating.group(1)!) ?? 0,
      'cover': _ogImage.firstMatch(html)?.group(1) ?? '',
      'synopsis': _synopsis(html),
    };
  }

  /// Danh sách chương (đầy đủ, nhúng trong trang chi tiết) — id `{slug}/{n}`.
  List<JsonMap> chapters(String html, {required String storyId}) => [
    for (final m in _chapterLi.allMatches(html))
      {
        'id': '$storyId/${int.parse(m.group(1)!)}',
        'name': _clean(m.group(2)!),
        'index': int.parse(m.group(1)!),
      },
  ];

  // ------------------------------------------------------ Nội dung chương

  /// Nội dung chương từ trang `/truyen/{slug}/chuong-{n}`.
  JsonMap chapterContent(String html, {required String storyId}) {
    final article = _article.firstMatch(html);
    final paragraphs = article == null
        ? const <String>[]
        : [
            for (final p in _paragraph.allMatches(article.group(1)!))
              _clean(p.group(1)!),
          ];
    final nav = {
      for (final m in _navLink.allMatches(html))
        m.group(2)!: _navId(m.group(1)!),
    };
    return {
      'id': '',
      'name': _chapterTitle(html),
      'index': _chapterIndex(html),
      'paragraphs': paragraphs,
      'isLocked': false,
      'prev_id': nav['Chương trước'],
      'next_id': nav['Chương tiếp'],
    };
  }

  // ------------------------------------------------------------ Thể loại

  /// Thể loại từ menu điều hướng (đa số nguồn mở `/the-loai` từ header).
  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {'id': m.group(1), 'name': _clean(m.group(2)!), 'slug': m.group(1)},
    ];
  }

  // ------------------------------------------------------------- Tiện ích

  /// Từ id chương `{slug}/{n}` tách slug truyện.
  static String bookIdOf(String id) => id.split('/').first;

  static List<String> _genres(String html) {
    // Vùng thể loại nằm giữa mốc "Thể loại:" và "Số chương" trong cột info.
    final start = html.indexOf('Thể loại:');
    final end = html.indexOf('Số chương');
    if (start < 0 || end < start) return const [];
    final zone = html.substring(start, end);
    return [
      for (final m in RegExp(r'/the-loai/([^"]+)').allMatches(zone))
        m.group(1)!,
    ];
  }

  static String? _bookSlug(String html) {
    // Rút từ link "chương 1 / đọc truyện" trên trang chi tiết.
    final m = RegExp(r'/truyen/([^"/]+)/chuong-\d+').firstMatch(html);
    if (m != null) return m.group(1);
    return RegExp(r'/truyen/([^"/]+)["/]').firstMatch(html)?.group(1);
  }

  static String? _navId(String path) {
    final m = RegExp(r'/truyen/([^/]+)/chuong-(\d+)').firstMatch(path);
    if (m == null) return null;
    return '${m.group(1)}/${int.parse(m.group(2)!)}';
  }

  static String _status(String block) {
    final m = RegExp(
      r'badge[^>]*>\s*(Hoàn|Đang ra|Mới)\s*</span>',
    ).firstMatch(block);
    return m == null ? '' : m.group(1)!;
  }

  static String _synopsis(String html) {
    final desc = _topDesc.firstMatch(html);
    if (desc == null) return '';
    // Synopsis gồm nhiều đoạn `<p>` — ghép lại, bỏ tag, tách dòng theo đoạn.
    final paras = [
      for (final p in _paragraph.allMatches(desc.group(1)!))
        _clean(p.group(1)!),
    ].where((p) => p.isNotEmpty);
    return paras.join('\n');
  }

  static String _ogName(String html) {
    final t = _ogTitle.firstMatch(html)?.group(1) ?? '';
    return _clean(t.split(' - ').first);
  }

  static String _chapterTitle(String html) {
    final m = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(html);
    if (m == null) return '';
    return _clean(m.group(1)!.split(' - ').first);
  }

  static int _chapterIndex(String html) {
    // Bóc từ title "Tên Chương N - site", không đụng nav prev/next.
    final t =
        RegExp(
          r'<title>(.*?)</title>',
          dotAll: true,
        ).firstMatch(html)?.group(1) ??
        '';
    final m = RegExp(
      r'(?:Chương|chương)\s*(\d+)',
    ).firstMatch(t.replaceAll(RegExp(r'<[^>]+>'), ' '));
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String _clean(String raw) => raw
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static int _int(String? s) {
    if (s == null) return 0;
    return int.tryParse(s.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
  }
}
