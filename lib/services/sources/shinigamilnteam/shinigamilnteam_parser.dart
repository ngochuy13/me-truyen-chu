import '../../json.dart';
import 'shinigamilnteam_text.dart';

/// Cào HTML của **shinigamilnteam.com** ra `JsonMap`.
///
/// Id truyện là `{id}-{slug}` (vd `17-breakers`); id chương là `{id}-{slug}`
/// của trang `/doc-truyen/...html` (bỏ đuôi `.html`). Bìa trả **đường dẫn
/// tương đối** — mapper dựng URL tuyệt đối.
class ShinigamiLnParser {
  const ShinigamiLnParser();

  // ------------------------------------------------------------ Danh sách

  /// Mỗi `div.glitem` là một thẻ truyện; cắt tới thẻ kế / thanh phân trang.
  static final RegExp _card = RegExp(
    r'<div class="glitem">(.*?)(?=<div class="glitem">|<div class="glmore">|$)',
    dotAll: true,
  );
  static final RegExp _cardStory = RegExp(
    r'<a class="story" href="/truyen/([^"]+)">(.*?)</a>',
    dotAll: true,
  );

  /// `style="background-image: url(&quot;{bìa}&quot;), url(mặc định)"`.
  static final RegExp _bgImage = RegExp(
    r'background-image: url\(&quot;(.*?)&quot;',
  );

  /// Thẻ truyện trong `<main>` của trang danh sách / thể loại / tình trạng
  /// (bảng xếp hạng cột phải nằm ngoài `<main>` nên bị bỏ tự nhiên).
  List<JsonMap> stories(String html) {
    final out = <JsonMap>[];
    for (final m in _card.allMatches(_main(html))) {
      final block = m.group(1)!;
      final story = _cardStory.firstMatch(block);
      if (story == null) continue;
      final name = ShinigamiLnText.strip(story.group(2)!);
      if (name.isEmpty) continue;
      out.add({
        'id': story.group(1),
        'slug': story.group(1),
        'name': name,
        'cover': _bgImage.firstMatch(block)?.group(1) ?? '',
      });
    }
    return out;
  }

  // ------------------------------------------------------------ Chi tiết

  /// `og:title` giữ đúng hoa/thường (`<h1>` bị viết HOA toàn bộ).
  static final RegExp _ogTitle = RegExp(
    r'property="og:title" content="([^"]*)"',
  );
  static final RegExp _h1 = RegExp(r'<h1 id="storytitle">(.*?)</h1>');
  static final RegExp _field = RegExp(
    r'<div class="field"><div class="key">([^<]*)</div>'
    r'<div class="value">(.*?)</div></div>',
    dotAll: true,
  );
  static final RegExp _anchorText = RegExp(r'<a[^>]*>(.*?)</a>', dotAll: true);

  /// Mô tả nằm trong `#sdetail .bcontent`; sau `<hr>` là ghi chú nhóm dịch
  /// (người dịch, "nghiêm cấm sao chép"…) — bỏ.
  static final RegExp _synopsis = RegExp(
    r'id="sdetail".*?<div class="bcontent">(.*?)<div class="bmore">',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/truyen/{id}-{slug}`.
  JsonMap story(String html, {required String id}) {
    final fields = {
      for (final m in _field.allMatches(html))
        ShinigamiLnText.strip(m.group(1)!): m.group(2)!,
    };
    final synopsis = _synopsis.firstMatch(html)?.group(1) ?? '';
    final info = html.indexOf('id="sinfo"');
    return {
      'id': id,
      'slug': id,
      'name': _name(html),
      'author': ShinigamiLnText.strip(fields['TÁC GIẢ'] ?? ''),
      'status': ShinigamiLnText.strip(fields['TÌNH TRẠNG'] ?? ''),
      'views': int.tryParse(ShinigamiLnText.strip(fields['LƯỢT XEM'] ?? '')),
      'genres': [
        for (final m in _anchorText.allMatches(fields['THỂ LOẠI'] ?? ''))
          ShinigamiLnText.strip(m.group(1)!).replaceFirst(RegExp(r'^,\s*'), ''),
      ].where((g) => g.isNotEmpty).toList(),
      'cover': info < 0
          ? ''
          : _bgImage.firstMatch(html.substring(info))?.group(1) ?? '',
      'chapters': chapters(html).length,
      'synopsis': ShinigamiLnText.paragraphs(
        synopsis.split(RegExp(r'<hr\s*/?>')).first,
      ).join('\n'),
    };
  }

  static String _name(String html) {
    final og = ShinigamiLnText.strip(_ogTitle.firstMatch(html)?.group(1) ?? '');
    if (og.isNotEmpty) return og.replaceFirst(RegExp(r'^Đọc truyện\s+'), '');
    return ShinigamiLnText.strip(_h1.firstMatch(html)?.group(1) ?? '');
  }

  // ------------------------------------------------- Danh sách chương

  /// Mỗi tập mở bằng `label.vtitle`, chương của tập nằm ngay sau tới tập kế.
  static final RegExp _volume = RegExp(
    r'<label class="vtitle"[^>]*>(.*?)</label>(.*?)(?=<label class="vtitle"|$)',
    dotAll: true,
  );
  static final RegExp _chapterLink = RegExp(
    r'<a class="chapter" href="/doc-truyen/([^"]+)\.html">'
    r'\s*<div class="ctitle">(.*?)</div>',
    dotAll: true,
  );

  /// Danh sách chương **đầy đủ** từ trang chi tiết, trải phẳng theo đúng thứ
  /// tự tập -> chương trên trang (id chương KHÔNG tăng dần theo thứ tự đọc nên
  /// không sắp lại theo id). Số thứ tự đánh liền 1..N qua mọi tập.
  List<JsonMap> chapters(String html) {
    final svol = html.indexOf('id="svol"');
    if (svol < 0) return const [];
    final seen = <String>{};
    final out = <JsonMap>[];
    for (final vol in _volume.allMatches(html.substring(svol))) {
      final volName = ShinigamiLnText.strip(vol.group(1)!);
      for (final m in _chapterLink.allMatches(vol.group(2)!)) {
        final id = m.group(1)!;
        if (!seen.add(id)) continue;
        out.add({
          'id': id,
          'index': out.length + 1,
          'name': _withVolume(volName, ShinigamiLnText.strip(m.group(2)!)),
        });
      }
    }
    return out;
  }

  /// Light novel hay đánh số chương lại từ đầu mỗi tập -> giữ tên tập làm
  /// tiền tố (`Vol 2 · Chương 1: ...`) cho khỏi lẫn.
  static String _withVolume(String volume, String title) {
    if (volume.isEmpty) return title;
    if (title.isEmpty) return volume;
    return '$volume · $title';
  }

  // ------------------------------------------------- Nội dung chương

  static final RegExp _content = RegExp(
    r'<div class="content noselect">(.*?)<div class="direct">',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(
    r'<h1 class="title">(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _chapterVolume = RegExp(
    r'<div class="stitle">(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _bookLink = RegExp(
    r'<a class="cur" href="/truyen/([^"]+)"',
  );
  static final RegExp _prev = RegExp(
    r'<a class="prev" href="/doc-truyen/([^"]+)\.html"',
  );
  static final RegExp _next = RegExp(
    r'<a class="next" href="/doc-truyen/([^"]+)\.html"',
  );

  /// Nội dung chương từ `/doc-truyen/{id}-{slug}.html`.
  ///
  /// Chữ nằm trong `div.content.noselect` (mỗi đoạn một `<p>`), điều hướng ở
  /// `div.direct` ngay sau: `a.prev` / `a.cur` (mục lục) / `a.next` — chương
  /// đầu/cuối thiếu hẳn thẻ tương ứng. Chỉ số chương KHÔNG có trên trang,
  /// backend tra từ danh sách chương.
  JsonMap chapterContent(String html, {required String id}) {
    final region = _content.firstMatch(html)?.group(1) ?? '';
    final paragraphs = ShinigamiLnText.paragraphs(region);
    return {
      'id': id,
      'name': _withVolume(
        ShinigamiLnText.strip(_chapterVolume.firstMatch(html)?.group(1) ?? ''),
        ShinigamiLnText.strip(_chapterTitle.firstMatch(html)?.group(1) ?? ''),
      ),
      'book_id': _bookLink.firstMatch(html)?.group(1) ?? '',
      'prev_id': _prev.firstMatch(html)?.group(1),
      'next_id': _next.firstMatch(html)?.group(1),
      // Chương "Ảnh minh hoạ" của light novel chỉ có `<img>`: ném lỗi thì
      // trang đọc mất luôn nút trước/sau -> kẹt ở chương đầu. Trả một dòng
      // ghi chú để vẫn lật tiếp được.
      'paragraphs': paragraphs.isEmpty && region.contains('<img')
          ? const [kImageOnlyNote]
          : paragraphs,
    };
  }

  /// Dòng thay cho chương chỉ gồm ảnh minh hoạ (app chưa hiển thị ảnh).
  static const String kImageOnlyNote =
      '(Chương này chỉ gồm ảnh minh hoạ — ứng dụng chưa hiển thị được ảnh.)';

  // ------------------------------------------------------------ Thể loại

  static final RegExp _genreLink = RegExp(
    r'<a href="/the-loai/([^"]+)">([^<]+)</a>',
  );

  /// Thể loại từ `/the-loai` (`#genre .bcontent`). Id là **đường dẫn chưa mã
  /// hoá** `the-loai/{Tên}` — site dùng thẳng tên có dấu cách làm slug.
  List<JsonMap> categories(String html) {
    final start = html.indexOf('id="genre"');
    if (start < 0) return const [];
    final seen = <String, JsonMap>{};
    for (final m in _genreLink.allMatches(html.substring(start))) {
      final name = ShinigamiLnText.strip(m.group(2)!);
      if (name.isEmpty) continue;
      seen.putIfAbsent(
        name,
        () => {'id': 'the-loai/${m.group(1)}', 'name': name},
      );
    }
    return seen.values.toList();
  }

  // ------------------------------------------------- Tiện ích

  /// Phần `<main>` của trang — bỏ menu đầu trang và cột phải.
  static String _main(String html) {
    final start = html.indexOf('<main');
    if (start < 0) return html;
    final end = html.indexOf('</main>', start);
    return end < 0 ? html.substring(start) : html.substring(start, end);
  }
}
