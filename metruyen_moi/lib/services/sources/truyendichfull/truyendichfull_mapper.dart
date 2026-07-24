import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch JSON của `api.truyendichfull.site` (Node, camelCase, id là UUID).
///
/// Khác hai nguồn kia ở ba chỗ: id là chuỗi UUID (không phải số/ObjectId), ảnh
/// bìa trả **đường dẫn tương đối** (`/uploads/...`), và nội dung chương là
/// **HTML thuần** (`<p>…</p>`) — không mã hoá, chỉ cần bóc thẻ.
class TruyenDichFullMapper extends SourceMapper {
  const TruyenDichFullMapper();

  /// Host phục vụ cả API lẫn ảnh bìa — dùng để nối đường dẫn tương đối.
  static const _cdn = 'https://api.truyendichfull.site';

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['title']),
    slug: '', // nguồn định danh bằng id, không dùng slug
    synopsis: Json.text(json['description']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    statusName: _statusName(json['status']),
    latestIndex: Json.integer(json['chapterCount']),
    newChapAt: Json.date(json['updatedAt']),
    publishedAt: Json.date(json['createdAt']),
    poster: Poster(url: _cover(json['coverImage'])),
    chapterCount: Json.integer(json['chapterCount']),
    viewCount: Json.integer(json['views']),
    genres: _genres(json['genres']),
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    totalBooks: Json.integer(json['storyCount']),
  );

  @override
  Chapter chapter(JsonMap json) => Chapter(
    id: Json.text(json['id']),
    name: Json.text(json['title']),
    index: Json.integer(json['order']),
    wordCount: 0, // API không trả số chữ
    viewCount: Json.integer(json['views']),
    isLocked: Json.flag(json['locked']),
  );

  @override
  ChapterNavItem chapterNav(JsonMap json) => ChapterNavItem(
    id: Json.text(json['id']),
    number: Json.integer(json['order']),
    isLocked: Json.flag(json['locked']),
  );

  @override
  AppUser user(JsonMap json) => AppUser(
    id: Json.text(json['id']),
    name: Json.text(json['username'], or: Json.text(json['name'])),
    email: Json.text(json['email']),
    avatar: Json.httpUrl(json['avatar']),
    level: 0,
    rank: '',
    isPremium: false,
  );

  @override
  Reading reading(JsonMap json) => Reading(
    bookId: Json.text(json['storyId']),
    chapterId: Json.text(json['chapterId']),
    chapterIndex: Json.integer(json['order']),
    updatedAt: Json.date(json['updatedAt']),
    book: json['story'] is JsonMap ? story(json['story']) : Story.unknown,
  );

  @override
  ChapterContent chapterContent(JsonMap json, {required String fallbackId}) =>
      ChapterContent(
        id: Json.text(json['id'], or: fallbackId),
        bookId: Json.text(json['storyId']),
        name: Json.text(json['title']),
        index: Json.integer(json['order']),
        paragraphs: htmlToParagraphs(Json.text(json['content'])),
        isLocked: Json.flag(json['locked']),
        // API không trả chương liền kề -> điều hướng qua select-list.
      );

  static String _statusName(dynamic v) => switch (Json.text(v).toUpperCase()) {
    'ONGOING' => 'Đang ra',
    'COMPLETED' => 'Hoàn thành',
    _ => '',
  };

  /// Ảnh bìa là đường dẫn tương đối (`/uploads/covers/...`) -> nối host.
  static String? _cover(dynamic v) {
    final s = Json.text(v);
    if (s.isEmpty) return null;
    return s.startsWith('http') ? s : '$_cdn$s';
  }

  static List<String> _genres(dynamic raw) => (raw is List ? raw : const [])
      .map((e) => Json.text(e is Map ? e['name'] : e))
      .where((e) => e.isNotEmpty)
      .toList();

  /// `<p>đoạn 1</p> <p>đoạn 2</p>` -> `['đoạn 1', 'đoạn 2']`.
  ///
  /// Tách theo `</p>`/`<br>`, bóc mọi thẻ còn lại, giải mã thực thể HTML rồi
  /// bỏ dòng trống. Không dùng package parser vì nội dung chỉ là `<p>` phẳng.
  static List<String> htmlToParagraphs(String html) {
    if (html.isEmpty) return const [];
    final broken = html
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    final text = _unescape(broken.replaceAll(RegExp(r'<[^>]+>'), ''));
    return text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// `&amp;` giải sau cùng để không nuốt nhầm phần đuôi của thực thể khác.
  static String _unescape(String s) => s
      .replaceAll('&quot;', '"')
      .replaceAll('&#34;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');
}
