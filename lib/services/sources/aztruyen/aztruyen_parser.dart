import '../../json.dart';
import '../../source/html_text.dart';
import 'aztruyen_list_parser.dart';

/// Cào trang **chi tiết** và trang **chương** của aztruyen.top ra `JsonMap`.
///
/// Id truyện là `{slug}-{id}`; id chương là `{slug}-{id}/{slug-chương}-{idChương}`.
/// Tên chương do tác giả tự đặt ("Intro", "1", "29/8", "Thông báo"…) nên số
/// thứ tự chương là **vị trí** trong mục lục, không đọc từ tên.
class AzTruyenParser {
  const AzTruyenParser();

  static final RegExp _name = RegExp(
    r'<h1[^>]*itemprop="name"[^>]*>(.*?)</h1>',
    dotAll: true,
  );
  static final RegExp _cover = RegExp(
    r'<img[^>]*\ssrc="([^"]+)"[^>]*itemprop="image"',
  );
  static final RegExp _author = RegExp(
    r'itemprop="author" href="https://aztruyen\.top/tac-gia/([^"/]+)/"[^>]*>'
    r'(.*?)</a>',
    dotAll: true,
  );
  static final RegExp _genre = RegExp(r'itemprop="genre" title="([^"]*)"');
  static final RegExp _status = RegExp(
    r'<p class="story_completed[^"]*">(.*?)</p>',
    dotAll: true,
  );
  static final RegExp _views = RegExp(
    r'<span>([\d.,]+)</span></strong>\s*<span class="text-muted">lượt đọc',
  );
  static final RegExp _votes = RegExp(
    r'<span>([\d.,]+)</span></strong>\s*<span class="text-muted">lượt thích',
  );

  /// Giới thiệu nằm trước khối `tag-meta` (hashtag tìm kiếm) — cắt ở đó.
  static final RegExp _synopsis = RegExp(
    r'itemprop="description">(.*?)(?:<div class="tag-meta"|</div>)',
    dotAll: true,
  );

  /// Chi tiết truyện từ trang `/{slug}-{id}/`. Tên rỗng = trang lỗi của site.
  JsonMap story(String html, {required String id}) {
    final author = _author.firstMatch(html);
    final chapters = this.chapters(html).length;
    final synopsis = _synopsis.firstMatch(html)?.group(1) ?? '';
    return {
      'id': id,
      'slug': id,
      'name': AzTruyenListParser.group(_name.firstMatch(html)),
      'author': author == null ? '' : HtmlText.strip(author.group(2)!),
      'author_id': author?.group(1) ?? '',
      'cover': _cover.firstMatch(html)?.group(1) ?? '',
      'status': AzTruyenListParser.group(_status.firstMatch(html)),
      'genres': _genre
          .allMatches(html)
          .map((m) => HtmlText.strip(m.group(1)!))
          .toSet()
          .toList(),
      'views': AzTruyenListParser.count(
        _views.firstMatch(html)?.group(1) ?? '',
      ),
      'votes': AzTruyenListParser.count(
        _votes.firstMatch(html)?.group(1) ?? '',
      ),
      'latest': chapters,
      'chapters': chapters,
      'synopsis': _clean(HtmlText.paragraphs(synopsis)).join('\n'),
    };
  }

  // ------------------------------------------------- Danh sách chương

  /// Mục lục đầy đủ nằm sau tiêu đề "Danh sách chương" (khối "Chương mới
  /// nhất" phía trên chỉ lặp 5 chương cuối — bỏ qua).
  static const String _tocTitle = 'Danh sách chương';
  static final RegExp _chapterLink = RegExp(
    r'<a href="https://aztruyen\.top/([^"/]+-\d+/[^"/]+-\d+)/" title="([^"]*)"',
  );

  /// Danh sách chương theo thứ tự mục lục, số thứ tự 1-based theo vị trí.
  List<JsonMap> chapters(String html) {
    final start = html.indexOf(_tocTitle);
    if (start < 0) return const [];
    final end = html.indexOf('</ul>', start);
    final toc = html.substring(start, end < 0 ? html.length : end);
    var index = 0;
    return [
      for (final m in _chapterLink.allMatches(toc))
        {
          'id': m.group(1)!,
          'index': ++index,
          'name': _chapterName(HtmlText.strip(m.group(2)!), index),
        },
    ];
  }

  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  /// Tên chỉ là con số ("12") -> "Chương 12" cho dễ đọc; tên khác giữ nguyên.
  static String _chapterName(String raw, int index) {
    if (raw.isEmpty) return 'Chương $index';
    return _digitsOnly.hasMatch(raw) ? 'Chương $raw' : raw;
  }

  // ------------------------------------------------- Nội dung chương

  /// Nội dung trong `div.chapter-content`, kết thúc ngay trước dòng quảng bá
  /// `p.chapter-end` ("Bạn đang đọc truyện trên…").
  static final RegExp _content = RegExp(
    r'<div class="chapter-content">(.*?)</div>\s*<p class="chapter-end"',
    dotAll: true,
  );
  static final RegExp _chapterTitle = RegExp(
    r'<h2 class="chapter-title"[^>]*>(.*?)</h2>',
    dotAll: true,
  );
  static final RegExp _prev = _navLink('prevChapter');
  static final RegExp _next = _navLink('nextChapter');

  /// Nút điều hướng — chương đầu/cuối có `href="#"` nên tự rơi ra ngoài.
  static RegExp _navLink(String cls) => RegExp(
    '<a[^>]*href="https://aztruyen\\.top/([^"]+)/"[^>]*class="$cls\\b',
  );

  /// Mục lục nhúng trong script "nhảy chương" — thứ tự khớp trang chi tiết,
  /// dùng để suy ra số thứ tự chương đang đọc.
  static final RegExp _jumpList = RegExp(
    r'var jsonData = \[(.*?)\];',
    dotAll: true,
  );
  static final RegExp _jumpId = RegExp(r'"id":(\d+)');

  /// Nội dung chương từ trang `/{slug}-{id}/{slug-chương}-{idChương}/`.
  JsonMap chapterContent(String html, {required String id}) {
    final region = _content.firstMatch(html)?.group(1) ?? '';
    return {
      'id': id,
      'index': _indexOf(html, id),
      'name': AzTruyenListParser.group(_chapterTitle.firstMatch(html)),
      'book_id': id.split('/').first,
      'prev_id': _prev.firstMatch(html)?.group(1),
      'next_id': _next.firstMatch(html)?.group(1),
      'paragraphs': _clean(HtmlText.paragraphs(region)),
      // Truyện chat/"texfic" chỉ gồm ảnh chụp màn hình — không có chữ thì
      // backend dựa cờ này báo lỗi rõ thay vì "không đọc được".
      'has_images': region.contains('<img'),
    };
  }

  static final RegExp _trailingId = RegExp(r'-(\d+)$');
  static final RegExp _invisible = RegExp('[​﻿]');

  /// Vị trí (1-based) của chương [id] trong mục lục nhúng; 0 khi không thấy.
  static int _indexOf(String html, String id) {
    final chapId = _trailingId.firstMatch(id)?.group(1);
    final list = _jumpList.firstMatch(html)?.group(1);
    if (chapId == null || list == null) return 0;
    final ids = _jumpId.allMatches(list).map((m) => m.group(1)).toList();
    return ids.indexOf(chapId) + 1;
  }

  /// Bỏ ký tự vô hình (zero-width space, BOM) mà trình soạn Wattpad hay chèn
  /// đầu đoạn, rồi bỏ dòng trống còn lại.
  static List<String> _clean(List<String> lines) => lines
      .map((s) => s.replaceAll(_invisible, '').trim())
      .where((s) => s.isNotEmpty)
      .toList();
}
