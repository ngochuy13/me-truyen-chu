/// Bóc chữ ra khỏi HTML — dùng chung cho nguồn trả nội dung HTML (chương của
/// `truyendichfull`) lẫn nguồn phải **cào cả trang** (`truyenhoan`).
///
/// Cố ý **không** kéo `package:html` về: những gì cần đọc đều là thẻ phẳng
/// (`<p>`, `<br>`, microdata `itemprop`) nên vài biểu thức chính quy gọn hơn cả
/// một cây DOM, và app khỏi gánh thêm phụ thuộc chỉ để đọc mấy dòng chữ.
class HtmlText {
  HtmlText._();

  static final RegExp _tag = RegExp(r'<[^>]+>');
  static final RegExp _blockBreak = RegExp(
    r'</p>|<br\s*/?>|</div>|</h\d>',
    caseSensitive: false,
  );
  static final RegExp _script = RegExp(
    r'<(script|style)[^>]*>.*?</\1>',
    caseSensitive: false,
    dotAll: true,
  );

  /// `<p>đoạn 1</p> <p>đoạn 2</p>` -> `['đoạn 1', 'đoạn 2']`.
  ///
  /// Ngắt dòng theo thẻ khối, bóc thẻ còn lại, giải mã thực thể rồi bỏ dòng
  /// trống — đúng thứ tự đó, đảo lại là dính chữ hai đoạn vào nhau.
  static List<String> paragraphs(String html) {
    if (html.isEmpty) return const [];
    final broken = html
        .replaceAll(_script, '')
        .replaceAll(_blockBreak, '\n')
        // Nguồn cào về hay lẫn CR của Windows dưới dạng thực thể.
        .replaceAll('&#13;', '\n');
    return unescape(broken.replaceAll(_tag, ''))
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Gộp cả khối HTML thành **một dòng** chữ (tên truyện, tên tác giả…).
  static String strip(String html) =>
      unescape(html.replaceAll(_script, '').replaceAll(_tag, ' '))
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  static final RegExp _numeric = RegExp(r'&#(x?)([0-9a-fA-F]+);');

  /// Giải thực thể HTML: mấy cái có tên + **mọi thực thể số** (`&#234;` = ê,
  /// `&#x1EA1;` = ạ) — trang tiếng Việt hay trộn cả hai kiểu trong một câu.
  ///
  /// `&amp;` giải sau cùng để không nuốt nhầm phần đuôi của thực thể khác.
  static String unescape(String s) => s
      .replaceAllMapped(_numeric, _fromCharCode)
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');

  /// Mã lạ (quá bảng Unicode) thì giữ nguyên chuỗi gốc thay vì ném lỗi.
  static String _fromCharCode(Match m) {
    final code = int.tryParse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16);
    if (code == null || code < 0 || code > 0x10FFFF) return m[0]!;
    return String.fromCharCode(code);
  }
}
