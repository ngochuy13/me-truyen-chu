import '../../json.dart';
import '../../source/html_text.dart';
import 'truyentv_site.dart';

/// Cào HTML của **TruyenTV** (`tvtruyen.vip`) ra `JsonMap` để mapper dùng chung
/// một đường với các nguồn khác. Trang render phía server, mọi thứ cần lấy đều
/// bám mốc ổn định (`id="comic_name"`, `class="info-mobile-card"`,
/// `id="chapter-content"`) chứ không bám class trình bày.
///
/// ⚠️ Site không có "trang 404 thật": URL sai trả một trang danh sách/trang chủ
/// hợp lệ. Mọi hàm phải chịu được "HTML hợp lệ nhưng không có dữ liệu cần" ->
/// trả rỗng thay vì ném lỗi.
class TruyenTvParser {
  final TruyenTvSite site;

  /// Id chương tìm được từ link điều hướng (prev/next) — `{slug}/chuong-{n}`.
  final RegExp _chapterPath;
  final RegExp _categoryLink;

  TruyenTvParser(this.site)
    : _chapterPath = RegExp(
        '^${site.baseUrl}'
        r'/([a-z0-9-]+/chuong-\d+)$',
      ),
      _categoryLink = RegExp(
        'href="${site.baseUrl}'
        r'/the-loai/([a-z0-9+\-]+)\.html"[^>]*title="([^"]*)"',
      );

  /// Mục danh sách — site chỉ có một khuôn card cho cả mobile lẫn desktop.
  static final RegExp _card = RegExp(
    r'<div class="info-mobile-card">(.*?)(?=<div class="info-mobile-card">|$)',
    dotAll: true,
  );

  /// Tiêu đề + slug của truyện nằm trong khối `.name`.
  static final RegExp _name = RegExp(
    r'<div class="name">\s*<a href="[^"]*/([a-z0-9-]+)\.html"[^>]*title="([^"]*)"',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(r'<img src="(https:[^"]+)"');
  static final RegExp _chapterNumber = RegExp(r'/chuong-(\d+)');
  static final RegExp _fullLabel = RegExp(r'label-title label-full');
  static final RegExp _viewCount = RegExp(
    r'view-count-inline">.*?([0-9][0-9.,]*)',
    dotAll: true,
  );

  // ---- Trang chi tiết ----
  static final RegExp _comicName = RegExp(r'id="comic_name"[^>]*>(.*?)</h3>');
  static final RegExp _detailCover = RegExp(r'itemprop="image"[^>]*src="([^"]+)"');
  static final RegExp _genre = RegExp(
    r'itemprop="genre"[^>]*title="([^"]*)"',
  );
  static final RegExp _author = RegExp(r'itemprop="author"[^>]*title="([^"]*)"');
  static final RegExp _status = RegExp(
    r'Trạng thái:</h3>.*?item-value">([^<]+)',
    dotAll: true,
  );
  static final RegExp _detailViews = RegExp(
    r'Lượt xem:</h3>[^<]*<[^>]*>([0-9][0-9.,]*)',
    dotAll: true,
  );

  /// Mô tả truyện chỉ có trong khối JSON-LD (`"description": "..."`), không có
  /// ngoài thân trang — bám thẳng vào đây.
  static final RegExp _ldDescription = RegExp(
    r'"description"\s*:\s*"((?:[^"\\]|\\.)*)"',
    dotAll: true,
  );

  // ---- Trang chương ----
  static final RegExp _chapterTitle = RegExp(
    r'class="chapter-title"[^>]*>\s*<span[^>]*><span>([^<]*)</span>',
    dotAll: true,
  );
  static final RegExp _chapterContent = RegExp(
    r'id="chapter-content"[^>]*>(.*?)<div class="clear"',
    dotAll: true,
  );

  /// Danh sách truyện của trang list / thể loại / tìm kiếm — chung một khuôn.
  List<JsonMap> stories(String html) {
    final seen = <String>{};
    final out = <JsonMap>[];
    for (final m in _card.allMatches(html)) {
      final s = _storyFromCard(m.group(1)!);
      if (s.isNotEmpty && seen.add(s['id']!)) out.add(s);
    }
    return out;
  }

  JsonMap _storyFromCard(String card) {
    final name = _name.firstMatch(card);
    if (name == null) return const {};
    final id = name.group(1)!;
    return {
      'id': id,
      'slug': id,
      'name': HtmlText.unescape(name.group(2)!),
      'cover': _cover.firstMatch(card)?.group(1),
      // Số chương mới nhất = số chương lớn nhất trong link `chuong-{n}`.
      'latest': _latestChapter(card),
      'status': _fullLabel.hasMatch(card) ? 'Full' : '',
      'views': _count(_viewCount.firstMatch(card)?.group(1)),
    };
  }

  /// Trang chi tiết truyện. [id] là slug app đang giữ.
  JsonMap story(String html, {required String id}) {
    final nameMatch = _comicName.firstMatch(html);
    final cover = _detailCover.firstMatch(html);
    return {
      'id': id,
      'slug': id,
      'name': nameMatch == null
          ? ''
          : HtmlText.strip(nameMatch.group(1)!),
      'cover': cover?.group(1),
      'synopsis': _synopsis(html),
      'genres': [
        for (final m in _genre.allMatches(html)) HtmlText.unescape(m.group(1)!),
      ],
      'author': HtmlText.unescape(_author.firstMatch(html)?.group(1) ?? ''),
      'status': _status.firstMatch(html)?.group(1)?.trim() ?? '',
      'views': _count(_detailViews.firstMatch(html)?.group(1)),
      'latest': _latestChapter(html),
    };
  }

  /// Nội dung chương từ `/chuong-{n}`. [id] là path `{slug}/chuong-{n}`.
  JsonMap chapterContent(String html, {required String id}) {
    final content = _chapterContent.firstMatch(html);
    final paragraphs = content == null
        ? const <String>[]
        : HtmlText.paragraphs(content.group(1)!);
    return {
      'id': id,
      'name': _chapterName(id, html),
      'index': _chapterIndex(id),
      'prev_id': _navId(html, 'chapter-modal-prev'),
      'next_id': _navId(html, 'chapter-modal-next'),
      'paragraphs': paragraphs,
    };
  }

  /// Thể loại lấy từ menu của bất kỳ trang nào — site không có endpoint riêng.
  List<JsonMap> categories(String html) {
    final seen = <String, JsonMap>{};
    for (final m in _categoryLink.allMatches(html)) {
      final id = m.group(1)!;
      if (id == 'tat-ca') continue; // mục "Tất cả", không phải thể loại
      seen.putIfAbsent(
        id,
        () => {'id': id, 'name': _categoryName(m.group(2)!)},
      );
    }
    return seen.values.toList();
  }

  String? _navId(String html, String anchor) {
    // Class attr có thể kèm token khác: `chapter-modal-prev disabled`,
    // `chapter-modal-next ` (đuôi cách) -> cho phép ký tự bất kỳ trong class.
    final link =
        RegExp('class="[^"]*$anchor[^"]*"[^>]*href="([^"]*)"').firstMatch(
          html,
        );
    // Hết chương thì nút next trỏ về trang truyện, không phải chương -> null.
    return _chapterPath.firstMatch(link?.group(1) ?? '')?.group(1);
  }

  static int _latestChapter(String html) {
    var max = 0;
    for (final m in _chapterNumber.allMatches(html)) {
      final n = int.parse(m.group(1)!);
      if (n > max) max = n;
    }
    return max;
  }

  static String _synopsis(String html) {
    final m = _ldDescription.firstMatch(html);
    if (m == null) return '';
    return _decodeJsonString(m.group(1)!).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Giải chuỗi JSON đã bắt được (xử lý `\n`, `\"`, `\\`…).
  static String _decodeJsonString(String s) =>
      s.replaceAllMapped(
        RegExp(r'\\(.)'),
        (m) => switch (m.group(1) ?? '') {
          'n' => '\n',
          't' => '\t',
          'r' => '\r',
          '"' => '"',
          '\\' => '\\',
          '/' => '/',
          final c => c,
        },
      );

  static int _chapterIndex(String id) => int.tryParse(
        RegExp(r'chuong-(\d+)').firstMatch(id)?.group(1) ?? '',
      ) ??
      0;

  static String _chapterName(String id, String html) {
    final raw = _chapterTitle.firstMatch(html)?.group(1);
    final title = raw == null ? '' : HtmlText.unescape(raw).trim();
    // Khuôn thật: "#5. Chương 5" — bỏ số thứ tự dẫn đầu cho sạch.
    return title.replaceFirst(RegExp(r'^#\d+\.\s*'), '');
  }

  static String _categoryName(String title) =>
      HtmlText.unescape(title).replaceFirst(RegExp(r'^Truyện\s+'), '').trim();

  /// "1.000" / "1,000" -> 1000; contaminate ký tự lạ -> 0.
  static int _count(String? raw) {
    if (raw == null) return 0;
    final cleaned = raw.replaceAll(RegExp(r'[.,](?=\d{3}(?:[.,]|$))'), '');
    return int.tryParse(cleaned) ?? 0;
  }
}
