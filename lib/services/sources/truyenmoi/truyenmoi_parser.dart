import '../../json.dart';
import '../../source/html_text.dart';

/// Cào HTML của **Truyện Mới** (`truyenmoi.app`) ra `JsonMap`.
///
/// Site Laravel SSR trả markup rõ ràng (không Cloudflare):
/// - Danh sách: mỗi truyện là `<article itemscope itemtype="...Book">` chứa
///   `<a href=".../truyen/{slug}" title="{tên}" itemprop="url">`, `<img src/>=`
///   ảnh bìa (có thể là `data-src` lazy), và ba dải meta: `<span itemprop=`
///   `"interactionCount">` (lượt xem), `<span aria-label="{Trạng thái}">` +
///   text trạng thái, `<span itemprop="numberOfPages">` (số chương).
/// - Chi tiết: `<h1>` (tên), khối `<ul>` sau đó có `Tác giả:` + link `/tac-gia/`,
///   `Thể loại:` + link `/the-loai/`, `Số chương:`, `Tình trạng:` (`Hoàn thành`
///   / `Đang ra`), `Lượt đọc:`; cốt truyện trong `og:description`.
/// - Chương: các `<a href=".../chuong-{n}">` trên trang chi tiết (chương 1 +
///   ~20 chương mới nhất).
/// - Nội dung chương: prose trong `<div id="chapter-content" class="...">`
///   (các thẻ `<p>`), prev/next là 2 `<a>` đầu tiên trỏ `.../chuong-{n}`.
class TruyenMoiParser {
  const TruyenMoiParser();

  // ------------------------------------------------------------ Danh sách

  /// Card truyện — hai layout dùng chung cùng một tập regex:
  /// `title` trên `<a itemprop="url">`, tác giả `<span itemprop="name">` cuối
  /// cùng trong card (author của sách), số chương trong `numberOfPages`.
  static final RegExp _card = RegExp(
    r'<article[^>]*itemscope[^>]*itemtype="https://schema.org/Book"[^>]*>(.*?)</article>',
    dotAll: true,
  );
  static final RegExp _cardLink = RegExp(
    r'<a[^>]*href="[^"]*/truyen/([a-z0-9-]+)"[^>]*title="([^"]*)"',
  );
  static final RegExp _img = RegExp(
    r'<img[^>]*?(?:src|data-src)="(https://[^"]+)"',
  );
  static final RegExp _authorName = RegExp(
    r'<span[^>]*itemprop="name"[^>]*>\s*([^<]+?)\s*</span>',
  );
  /// Chấm trạng thái `<span aria-label="..." class="status..."></span>` rồi
  /// đến text trạng thái thật (`Hoàn thành` / `Đang ra`).
  static final RegExp _cardStatus = RegExp(
    r'class="status[^"]*"[^>]*></span>\s*([^<]{2,20})',
  );
  static final RegExp _cardPageCount = RegExp(
    r'<span[^>]*itemprop="numberOfPages"[^>]*>\s*([^<]+?)\s*</span>',
  );

  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    final seen = <String>{};
    for (final m in _card.allMatches(html)) {
      final card = m.group(1)!;
      final link = _cardLink.firstMatch(card);
      if (link == null) continue;
      final slug = link.group(1)!;
      if (!seen.add(slug)) continue;
      // (Trạng thái `<span aria-label=... class=status...>` nằm ngay trước text
      // trạng thái, số chương trong `numberOfPages` — kiểu "2560 chương".)
      final pageCount = _cardPageCount.firstMatch(card)?.group(1) ?? '';
      final pageDigits = pageCount.replaceAll(RegExp(r'[^\d]'), '');
      out.add({
        'id': slug,
        'slug': slug,
        'name': HtmlText.strip(link.group(2)!),
        'cover': _img.firstMatch(card)?.group(1) ?? '',
        'author': HtmlText.strip(_authorName.firstMatch(card)?.group(1) ?? ''),
        'status': HtmlText.strip(_cardStatus.firstMatch(card)?.group(1) ?? ''),
        'chapterCount': int.tryParse(pageDigits) ?? 0,
        'viewCount': _interactionCount(card),
        'genres': const <String>[],
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết
  // Khối meta trên trang chi tiết:
  //   <h1>Quang Âm Chi Ngoại</h1>
  //   <ul ...><li>Tác giả:</li><a href=.../tac-gia/{slug}>Nhĩ Căn</a>
  //          <li>Thể loại:</li><a href=.../truyen/the-loai/{slug}>Tiên Hiệp</a>
  //          <li>Số chương:</li>2560
  //          <li>Tình trạng:</li><span class="badge...">Hoàn thành</span>
  //          <li>Lượt đọc:</li>349,740

  static final RegExp _title = RegExp(r'<h1[^>]*>(.*?)</h1>', dotAll: true);
  static final RegExp _author = RegExp(
    r'Tác giả:</div><a[^>]*href="[^"]*/tac-gia/[^"]*"[^>]*>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _genreLink = RegExp(
    r'Thể loại:</div>\s*(.*?)</li>',
    dotAll: true,
  );
  static final RegExp _genreItem = RegExp(
    r'href="[^"]*/truyen/the-loai/[a-z0-9-]+"[^>]*>\s*([^<]+?)\s*</a>',
  );
  static final RegExp _chapterCount = RegExp(
    r'Số chương:</div>\s*<div[^>]*>\s*([^<]+?)\s*</div>',
  );
  static final RegExp _status = RegExp(
    r'Tình trạng:</div><span[^>]*>\s*([^<]+?)\s*</span>',
  );
  static final RegExp _views = RegExp(
    r'Lượt đọc:</div><span[^>]*>\s*([^<]+?)\s*</span>',
  );
  static final RegExp _ogDescription = RegExp(
    r'<meta\s+property="og:description"\s+content="([^"]*)"',
  );

  JsonMap story(String html, {required String id}) {
    final title = _title.firstMatch(html);
    if (title == null) return {'id': id, 'name': ''};
    final genreBox = _genreLink.firstMatch(html)?.group(1) ?? '';
    final views = _views.firstMatch(html)?.group(1) ?? '';
    final chapters = _chapterCount.firstMatch(html)?.group(1) ?? '';
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.strip(title.group(1)!),
      'author': HtmlText.strip(_author.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final m in _genreItem.allMatches(genreBox))
          HtmlText.strip(m.group(1)!),
      ]..removeWhere((g) => g.isEmpty),
      'chapterCount':
          int.tryParse(chapters.replaceAll(RegExp(r'[^\d]'), '')) ?? 0,
      'status': HtmlText.strip(_status.firstMatch(html)?.group(1) ?? ''),
      'viewCount': int.tryParse(views.replaceAll(RegExp(r'[^\d]'), '')) ?? 0,
      'synopsis': HtmlText.strip(
        _ogDescription.firstMatch(html)?.group(1) ?? '',
      ),
    };
  }

  // --------------------------------------------------------------- Chương

  /// Các `<a href=".../truyen/{slug}/chuong-{n}">` trên trang chi tiết.
  static final RegExp _chapterLink = RegExp(
    r'href="[^"]*/truyen/[a-z0-9-]+/chuong-(\d+)"',
  );

  List<JsonMap> chapters(String html, {required String bookId}) {
    final out = <JsonMap>[];
    final seen = <int>{};
    for (final m in _chapterLink.allMatches(html)) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n == 0 || !seen.add(n)) continue;
      out.add({'id': '$bookId/chuong-$n', 'name': 'Chương $n', 'index': n});
    }
    out.sort((a, b) => Json.integer(a['index']).compareTo(Json.integer(b['index'])));
    return out;
  }

  // ------------------------------------------------- Nội dung chương

  /// Prose nằm trong `<div id="chapter-content" ...>` (các thẻ `<p>`).
  static final RegExp _contentBox = RegExp(
    r'<div[^>]*id="chapter-content"[^>]*>(.*?)</div>',
    dotAll: true,
  );

  JsonMap chapterContent(String html, {required String id}) {
    final box = _contentBox.firstMatch(html)?.group(1);
    final paragraphs = box == null
        ? const <String>[]
        : HtmlText
              .paragraphs(box)
              .where((p) => p.length > 5)
              .toList();
    return {
      'id': id,
      'name': '',
      'index': _chapterIndex(id),
      // Prev/next: 2 anchor đầu tiên trỏ `.../chuong-{n}` trên trang chương;
      // anchor thứ nhất là prev (hoặc chính mình), thứ hai là next.
      'prev_id': null,
      'next_id': null,
      'paragraphs': paragraphs,
    };
  }

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreNav = RegExp(
    r'href="[^"]*/truyen/the-loai/([a-z0-9-]+)"[^>]*>\s*([^<]+?)\s*</a>',
  );

  List<JsonMap> categories(String html) {
    final seen = <String>{};
    return [
      for (final m in _genreNav.allMatches(html))
        if (seen.add(m.group(1)!))
          {
            'id': m.group(1),
            'slug': m.group(1),
            'name': HtmlText.strip(m.group(2)!),
          },
    ];
  }

  // ------------------------------------------------------- Search (HTML)

  /// Trang chủ có thanh tìm kiếm đổ về `/truyen` (danh sách các truyện) —
  /// không có endpoint tìm kiếm từ khoá riêng; fetchStories theo genre là đủ.
  List<JsonMap> searchResults(String html) => stories(html);

  // ------------------------------------------------------------- Tiện ích

  static final RegExp _interaction = RegExp(
    r'<span[^>]*itemprop="interactionCount"[^>]*>\s*([^<]+?)\s*</span>',
  );

  static int _interactionCount(String card) {
    final v = _interaction.firstMatch(card)?.group(1) ?? '';
    if (v.isEmpty) return 0;
    final digits = v.replaceAll(RegExp(r'[^\d]'), '');
    return int.tryParse(digits) ?? 0;
  }

  static int _chapterIndex(String id) =>
      int.tryParse(RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '') ?? 0;
}
