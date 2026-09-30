import '../../json.dart';
import '../../source/html_text.dart';

/// Cào trang đọc chương HTML của **truyendich.space** ra `JsonMap`.
///
/// Chỉ nội dung chương mới phải cào — mọi thứ khác đi qua JSON API (xem
/// `TruyenDichSpaceSite`). Id chương là `{slug}/chuong-{n}`.
class TruyenDichSpaceParser {
  const TruyenDichSpaceParser();

  /// Nội dung nằm trong `div#original-content-tab` (ngay trong
  /// `section[itemProp=text]`), mỗi đoạn một `<p>`. Bản dịch AI còn bọc chữ
  /// trong thẻ lạ `<content>…</content>` (mỗi thẻ một `<p>` riêng) — bóc thẻ
  /// xong thành dòng rỗng, [HtmlText.paragraphs] tự bỏ.
  static final RegExp _contentRegion = RegExp(
    r'id="original-content-tab"[^>]*>(.*?)</div>\s*</section>',
    dotAll: true,
  );

  /// Tên chương: `<h1 ... itemProp="name">Tế Tự</h1>` (breadcrumb cũng dùng
  /// `itemProp="name"` nhưng trên thẻ `span`, không phải `h1`).
  static final RegExp _title = RegExp(
    r'<h1[^>]*itemProp="name"[^>]*>(.*?)</h1>',
    dotAll: true,
  );

  /// Số chương liền kề lấy từ payload RSC nhúng trong trang
  /// (`\"prev_chapter_number\":4` — JSON bị escape trong chuỗi JS). `null`
  /// ở chương đầu/cuối.
  static final RegExp _prev = RegExp(
    r'prev_chapter_number\\?"\s*:\s*(\d+|null)',
  );
  static final RegExp _next = RegExp(
    r'next_chapter_number\\?"\s*:\s*(\d+|null)',
  );

  /// Nội dung chương từ trang `/doc-truyen/{slug}/chuong-{n}`.
  JsonMap chapterContent(String html, {required String id}) {
    final region = _contentRegion.firstMatch(html);
    final index = indexFromId(id);
    final slug = id.split('/').first;
    final title = HtmlText.strip(_title.firstMatch(html)?.group(1) ?? '');
    return {
      'id': id,
      'index': index,
      'name': chapterName(index, title),
      'book_id': slug,
      'prev_id': _neighbour(_prev.firstMatch(html), slug),
      'next_id': _neighbour(_next.firstMatch(html), slug),
      'paragraphs': region == null
          ? const <String>[]
          : HtmlText.paragraphs(region.group(1)!),
    };
  }

  /// `Chương 5: Tế Tự` — tiêu đề site không kèm số chương nên tự ghép.
  static String chapterName(int index, String title) =>
      title.isEmpty ? 'Chương $index' : 'Chương $index: $title';

  /// Số chương từ id `{slug}/chuong-{n}`.
  static int indexFromId(String id) {
    final m = RegExp(r'/chuong-(\d+)$').firstMatch(id);
    return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
  }

  static String? _neighbour(RegExpMatch? m, String slug) {
    final n = int.tryParse(m?.group(1) ?? '');
    return n == null || n < 1 ? null : '$slug/chuong-$n';
  }
}
