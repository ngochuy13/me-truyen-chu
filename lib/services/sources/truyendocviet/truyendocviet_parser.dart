import 'dart:convert';

import '../../json.dart';

/// Bóc dữ liệu của **Truyện Đọc Việt** (`truyendocviet.shop`) ra `JsonMap`.
///
/// Nguồn này lai hai đường:
/// - **JSON API**: `/api/v1/books/filter` (danh sách/lọc), `/api/v1/books/search`
///   (tìm kiếm), `/api/v1/chapters/listByBook` (danh sách chương) — mỗi object
///   ở đây tự đặt khoá chuẩn hoá để mapper dùng chung.
/// - **Trang SSR**: chi tiết truyện & nội dung chương nhúng toàn bộ trạng thái
///   trong `window.__INITIAL_DATA__` — parser bóc ngược JSON đó ra.
///
/// Parser thuần (không gọi mạng): nhận HTML/JSON đã tải và trả `JsonMap` với
/// khoá do chính nơi này định nghĩa.
class TruyenDocVietParser {
  const TruyenDocVietParser();

  /// Mở chéo `window.__INITIAL_DATA__ = {...}</script>` — JSON không chứa
  /// `</script>` nên neo vào đó là an toàn.
  static final RegExp _initial = RegExp(
    r'window\.__INITIAL_DATA__\s*=\s*(\{.*?\})\s*</script>',
    dotAll: true,
  );

  /// Bóc `window.__INITIAL_DATA__` từ trang SSR -> JsonMap. Rỗng nếu không có.
  JsonMap extractInitialData(String html) {
    final m = _initial.firstMatch(html);
    if (m == null) return const {};
    try {
      final d = json.decode(m.group(1)!);
      return d is Map ? d.cast<String, dynamic>() : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Id số của sách (`CurrentBook._id`) — cần cho `/chapters/listByBook`.
  String bookNumericId(JsonMap initial) => initial['CurrentBook'] is Map
      ? ((initial['CurrentBook'] as Map)['_id']?.toString() ?? '')
      : '';

  /// Danh sách sách từ một `Results` của JSON API (filter/search).
  List<JsonMap> booksFromResults(dynamic results) =>
      Json.objects(results).map(_book).toList();

  /// Sách chi tiết từ trang SSR: `CurrentBook` + thống kê `PageData` + thể loại
  /// giải qua `Categories`. Rỗng khi không có sách (soft 404).
  JsonMap detailBook(JsonMap initial) {
    final book = _book(
      initial['CurrentBook'] is Map
          ? (initial['CurrentBook'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{},
    );
    final pd = _pageData(initial);
    book['views'] = Json.integer(pd['totalViews']);
    book['follows'] = Json.integer(pd['totalFollows']);
    book['genres'] = _genres(book['subCategoryIds'], _categories(initial));
    return book;
  }

  /// Sách của một tác giả từ trang `/tac-gia/{slug}.html` — `PageData.arrAuthorBooks`.
  List<JsonMap> authorBooks(JsonMap initial) =>
      Json.objects(_pageData(initial)['arrAuthorBooks']).map(_book).toList();

  /// Danh sách thể loại từ trang SSR `Categories`.
  List<JsonMap> categories(JsonMap initial) => _categories(
    initial,
  ).where((c) => c['name'].toString().isNotEmpty).toList();

  /// Danh sách chương từ `Results` của `/chapters/listByBook`. Id chương là
  /// `{slug}/{chapterId}` để backend bóc lại được trang đọc khi mở chương.
  List<JsonMap> chapters(dynamic results, {required String slug}) =>
      Json.objects(results)
          .map(
            (c) => {
              'id': '$slug/${c['_id']}',
              'name': Json.text(c['ContentTitle']),
              'index': Json.integer(c['ContentOrder']),
            },
          )
          .toList();

  /// Nội dung chương từ trang đọc SSR: `chapterInfo.Description` (text, ngắt
  /// dòng `\n`) + chương trước/sau.
  JsonMap chapterContent(JsonMap initial, {required String slug}) {
    final ci =
        initial['PageData'] is Map &&
            (initial['PageData'] as Map)['chapterInfo'] is Map
        ? ((initial['PageData'] as Map)['chapterInfo'] as Map)
              .cast<String, dynamic>()
        : const <String, dynamic>{};
    final desc = Json.text(ci['Description']);
    // Truyện VIP chỉ mở tự do ~100 chương đầu; từ đó trở đi site trả `IsVip`
    // kèm lời mời đăng nhập (thực chất phải nạp VIP / mua truyện) -> coi là
    // khoá và bỏ lời mời đó, để reader hiện màn hình khoá thay vì in nó ra.
    // Tài khoản đã mua truyện / có VIP: chương vẫn mang `IsVip` nhưng kèm
    // `MemberCanReadFull` -> là nội dung thật, không khoá.
    final isLocked =
        (Json.flag(ci['IsVip']) && !Json.flag(ci['MemberCanReadFull'])) ||
        desc.toLowerCase().contains('đăng nhập để đọc');
    final paragraphs = isLocked
        ? const <String>[]
        : desc
              .split('\n')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
    final chapterId = ci['_id']?.toString() ?? '';
    return {
      'id': chapterId.isEmpty ? '' : '$slug/$chapterId',
      'name': Json.text(ci['ContentTitle']),
      'index': Json.integer(ci['ContentOrder']),
      'paragraphs': paragraphs,
      'isLocked': isLocked,
      'prev_id': _navId(slug, _pageData(initial)['prevChapterInfo']),
      'next_id': _navId(slug, _pageData(initial)['nextChapterInfo']),
    };
  }

  static String? _navId(String slug, dynamic info) {
    if (info is! Map) return null;
    final id = info['_id']?.toString() ?? '';
    return id.isEmpty ? null : '$slug/$id';
  }

  static JsonMap _pageData(JsonMap initial) => initial['PageData'] is Map
      ? (initial['PageData'] as Map).cast<String, dynamic>()
      : const <String, dynamic>{};

  /// Chuẩn hoá một object sách (mức danh sách lẫn chi tiết dùng chung).
  static JsonMap _book(JsonMap b) {
    final authors = Json.objects(b['ListAuthors']);
    final author = authors.isNotEmpty ? authors.first : null;
    final note2 = (Json.text(b['Note2'])).toUpperCase();
    return {
      'subCategoryIds': b['SubCategories'],
      'id': b['_id']?.toString() ?? '',
      'name': Json.text(b['ContentTitle'], or: Json.text(b['SeoTitle'])),
      'slug': Json.text(b['SeoUrl'], or: Json.text(b['Alias'])),
      'synopsis': Json.text(b['Recap'], or: Json.text(b['SeoDescription'])),
      'author': author != null ? Json.text(author['ContentTitle']) : '',
      // authorId là **slug** tác giả — trang `/tac-gia/{slug}.html` đọc theo đó.
      'authorId': author != null ? Json.text(author['SeoUrl']) : '',
      'status': note2.isEmpty
          ? ''
          : (note2.contains('NOT_') ? 'Đang ra' : 'Hoàn thành'),
      'latest': Json.integer(b['ChapterCount']),
      'views': Json.integer(b['TotalViews']),
      'follows': Json.integer(b['TotalFollows']),
      // Cả filter API lẫn `CurrentBook` (SSR) đều mang `IsVip` cấp truyện.
      'isVip': Json.flag(b['IsVip']),
      'cover': Json.text(b['Thumbnail']),
      'newChapAt': Json.date(b['ModifiedDate']),
      'genres': const <String>[],
    };
  }

  static List<JsonMap> _categories(JsonMap initial) =>
      Json.objects(initial['Categories'])
          .map(
            (c) => {
              'id': c['_id']?.toString() ?? '',
              'name': Json.text(c['CategoryName']),
              'slug': Json.text(c['Alias']),
            },
          )
          .toList();

  /// Giải id thể loại con (`SubCategories`) qua danh sách `Categories`.
  static List<String> _genres(dynamic subCategories, List<JsonMap> categories) {
    final ids = subCategories is List
        ? subCategories.map((e) => e?.toString()).whereType<String>().toSet()
        : <String>{};
    if (ids.isEmpty || categories.isEmpty) return const [];
    final byId = {for (final c in categories) c['id']: Json.text(c['name'])};
    return ids
        .map((id) => byId[id])
        .where((n) => n != null && n.isNotEmpty)
        .cast<String>()
        .toList();
  }
}
