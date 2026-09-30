import '../../source/html_text.dart';

/// Bóc chữ HTML của **shinigamilnteam.com**.
///
/// Mô tả truyện do trình soạn thảo cũ đổ ra bằng **thực thể có tên**
/// (`&agrave;`, `&ecirc;`, `&ldquo;`) mà [HtmlText.unescape] dùng chung không
/// dịch — giải trước ở đây rồi mới giao cho [HtmlText].
///
/// TODO: gộp bảng này vào `HtmlText` (metruyenhotvn cũng tự giữ một bảng riêng)
/// — để riêng vì lượt này không được sửa file ngoài thư mục nguồn.
class ShinigamiLnText {
  ShinigamiLnText._();

  /// Hậu tố dấu -> (chữ gốc, chữ có dấu) cùng vị trí. Chỉ gồm dải Latin-1 —
  /// chữ Việt riêng (ă, ơ, ư, ạ…) không có thực thể tên trong HTML4, site gõ
  /// thẳng UTF-8.
  static const Map<String, (String, String)> _accents = {
    'grave': ('aeiouAEIOU', 'àèìòùÀÈÌÒÙ'),
    'acute': ('aeiouyAEIOUY', 'áéíóúýÁÉÍÓÚÝ'),
    'circ': ('aeiouAEIOU', 'âêîôûÂÊÎÔÛ'),
    'tilde': ('aonAON', 'ãõñÃÕÑ'),
    'uml': ('aeiouyAEIOU', 'äëïöüÿÄËÏÖÜ'),
  };

  static const Map<String, String> _punct = {
    'ldquo': '“',
    'rdquo': '”',
    'lsquo': '‘',
    'rsquo': '’',
    'hellip': '…',
    'ndash': '–',
    'mdash': '—',
    'laquo': '«',
    'raquo': '»',
    'copy': '©',
  };

  static final Map<String, String> _named = {
    for (final e in _accents.entries)
      for (var i = 0; i < e.value.$1.length; i++)
        '${e.value.$1[i]}${e.key}': e.value.$2[i],
    ..._punct,
  };

  static final RegExp _entity = RegExp(r'&([a-zA-Z]+);');

  /// Giải thực thể có tên đã biết; thực thể lạ (và `&amp;`, `&quot;`…) để
  /// nguyên cho [HtmlText.unescape] lo.
  static String decode(String html) =>
      html.replaceAllMapped(_entity, (m) => _named[m[1]] ?? m[0]!);

  static List<String> paragraphs(String html) =>
      HtmlText.paragraphs(decode(html));

  static String strip(String html) => HtmlText.strip(decode(html));
}
