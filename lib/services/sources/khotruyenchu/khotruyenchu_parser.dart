import '../../json.dart';
import '../../source/html_text.dart';

/// Bóc dữ liệu thô của **khotruyenchu** ra `JsonMap` cho mapper: JSON REST API
/// (term truyện, post chương) và vài khối HTML API không có (bìa, tác giả).
///
/// ⚠️ Trang lạ trả HTML hợp lệ nhưng trống — mọi hàm trả rỗng, không ném lỗi.
class KhoTruyenChuParser {
  const KhoTruyenChuParser();

  // ------------------------------------------------------------ REST API

  /// Term `bo_truyen` -> truyện. Tên/mô tả có thực thể HTML (`&#8211;`).
  JsonMap storyFromTerm(JsonMap term, {String cover = ''}) => {
    'id': Json.text(term['slug']),
    'name': HtmlText.strip(Json.text(term['name'])),
    'synopsis': HtmlText.strip(Json.text(term['description'])),
    'total': Json.integer(term['count']),
    'cover': cover,
  };

  static final RegExp _chapterNo = RegExp(
    r'Chương\s*(\d+)',
    caseSensitive: false,
  );

  /// Số chương đọc từ tiêu đề ("Chương 12: ...") — chỉ là phương án dự phòng
  /// khi chưa có mục lục, xem [chapterFromPost].
  static int chapterIndex(String title) =>
      int.tryParse(_chapterNo.firstMatch(title)?.group(1) ?? '') ?? 0;

  /// Post -> chương. Id chương là `{slug truyện}/{slug post}` — slug post đã
  /// duy nhất toàn site, ghép thêm slug truyện để nội dung biết thuộc truyện nào.
  ///
  /// Số chương là **vị trí** ([position], đếm từ 1 theo thứ tự đăng), không đọc
  /// từ tiêu đề: nhóm dịch gõ nhầm số (chương thứ 80 của "Cao Võ Kỉ Nguyên" tên
  /// "Chương 29"), đọc tiêu đề là mục lục nhảy lùi.
  JsonMap chapterFromPost(
    JsonMap post, {
    required String bookId,
    required int position,
  }) => {
    'id': '$bookId/${Json.text(post['slug'])}',
    'name': HtmlText.strip(Json.text(_rendered(post['title']))),
    'index': position,
  };

  /// Post đủ nội dung -> chương đọc. `content.rendered` là một `<p>` dài, các
  /// đoạn ngăn bằng `<br />`. [index] lấy từ mục lục nếu đã có.
  JsonMap chapterContent(JsonMap post, {required String id, int? index}) {
    final name = HtmlText.strip(Json.text(_rendered(post['title'])));
    return {
      'id': id,
      'name': name,
      'index': index ?? chapterIndex(name),
      'paragraphs': HtmlText.paragraphs(Json.text(_rendered(post['content']))),
    };
  }

  static dynamic _rendered(dynamic field) =>
      field is Map ? field['rendered'] : field;

  // ---------------------------------------------------------------- HTML

  /// Link truyện kèm ảnh lazy (`data-src`) ngay trong thẻ `<a>` — khuôn chung
  /// của mọi khối trang chủ (xếp hạng, mới cập nhật, theo thể loại).
  static final RegExp _thumb = RegExp(
    r'href="[^"]*/truyen/([a-z0-9-]+)/"[^>]*>(?:(?!</a>).){0,400}?data-src="([^"]+)"',
    dotAll: true,
  );

  /// `slug -> ảnh bìa` gom từ trang chủ. API không trả bìa nên đây là nguồn bìa
  /// duy nhất cho danh sách/tìm kiếm.
  Map<String, String> covers(String html) => {
    for (final m in _thumb.allMatches(html).toList().reversed)
      m.group(1)!: m.group(2)!,
  };

  static final RegExp _latestBlock = RegExp(
    r'class="latest-stories-list">(.*?)(?=<h2|</main>|$)',
    dotAll: true,
  );
  static final RegExp _latestItem = RegExp(
    r'<a href="[^"]*/truyen/([a-z0-9-]+)/" class="story-list-item">(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _latestTitle = RegExp(
    r'class="story-list-title">(.*?)</h3>',
    dotAll: true,
  );
  static final RegExp _latestAuthor = RegExp(
    r'class="story-list-author">(.*?)</div>',
    dotAll: true,
  );
  static final RegExp _dataSrc = RegExp(r'data-src="([^"]+)"');

  /// Khối "⚡ Truyện mới cập nhật" trên trang chủ — đúng thứ tự site xếp.
  List<JsonMap> latest(String html) {
    final block = _latestBlock.firstMatch(html)?.group(1) ?? '';
    return [
      for (final m in _latestItem.allMatches(block))
        {
          'id': m.group(1),
          'name': HtmlText.strip(
            _latestTitle.firstMatch(m.group(2)!)?.group(1) ?? '',
          ),
          'author': _stripIcon(
            _latestAuthor.firstMatch(m.group(2)!)?.group(1) ?? '',
          ),
          'cover': _dataSrc.firstMatch(m.group(2)!)?.group(1) ?? '',
        },
    ];
  }

  static final RegExp _detailTitle = RegExp(
    r'<h1 class="truyen-title">(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _detailAuthor = RegExp(
    r'Tác giả:\s*<strong>\s*<a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _detailGenres = RegExp(
    r'Thể loại:\s*<strong>(.*?)</strong>',
    dotAll: true,
  );
  static final RegExp _anchorText = RegExp(r'<a[^>]*>(.*?)</a>', dotAll: true);
  static final RegExp _detailCover = RegExp(
    r'data-src="([^"]+)"[^>]*class="[^"]*wp-post-image',
  );

  /// Phần chi tiết chỉ trang HTML có: tên, bìa, tác giả, thể loại.
  JsonMap detail(String html) {
    final genres = _detailGenres.firstMatch(html)?.group(1) ?? '';
    return {
      'name': HtmlText.strip(_detailTitle.firstMatch(html)?.group(1) ?? ''),
      'author': HtmlText.strip(_detailAuthor.firstMatch(html)?.group(1) ?? ''),
      'genres': [
        for (final a in _anchorText.allMatches(genres))
          HtmlText.strip(a.group(1)!),
      ],
      'cover': _detailCover.firstMatch(html)?.group(1) ?? '',
    };
  }

  /// "✍️ Phong Tiên" -> "Phong Tiên".
  static String _stripIcon(String raw) => HtmlText.strip(
    raw,
  ).replaceFirst(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), '');
}
