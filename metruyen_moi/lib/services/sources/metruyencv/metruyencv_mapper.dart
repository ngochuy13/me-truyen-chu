import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import 'metruyencv_crypto.dart';
import '../../source/source_mapper.dart';

/// Dịch JSON của `worker.metruyencv.com` (Laravel, snake_case, id số).
class MetruyenCvMapper extends SourceMapper {
  const MetruyenCvMapper();

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    synopsis: Json.text(json['synopsis']),
    author: _author(json['author']),
    authorId: _authorId(json['author']),
    uploader: _uploader(json['creator']),
    statusName: Json.text(json['status_name']),
    latestIndex: Json.integer(json['latest_index']),
    newChapAt: Json.date(json['new_chap_at']),
    publishedAt: Json.date(json['published_at']),
    poster: Poster(url: _posterUrl(json['poster'])),
    chapterCount: Json.integer(json['chapter_count']),
    viewCount: Json.integer(json['view_count']),
    wordCount: Json.integer(json['word_count']),
    voteCount: Json.integer(json['vote_count']),
    reviewScore: Json.decimal(json['review_score']),
    bookmarkCount: Json.integer(json['bookmark_count']),
    genres: _genres(json['genres']),
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    totalBooks: Json.integer(json['book_count']),
  );

  @override
  Chapter chapter(JsonMap json) => Chapter(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    index: Json.integer(json['index']),
    wordCount: Json.integer(json['word_count']),
    viewCount: Json.integer(json['view_count']),
    isLocked:
        Json.flag(json['is_locked']) || Json.integer(json['unlock_price']) > 0,
  );

  @override
  ChapterNavItem chapterNav(JsonMap json) => ChapterNavItem(
    id: Json.text(json['id']),
    number: Json.integer(json['index']),
    isLocked: Json.flag(json['is_locked']),
  );

  @override
  AppUser user(JsonMap json) => AppUser(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    email: Json.text(json['email']),
    avatar: Json.httpUrl(json['avatar']),
    level: Json.integer(json['level']),
    rank: Json.text(json['rank']),
    isPremium: json['expire_premium_at'] != null,
  );

  @override
  Reading reading(JsonMap json) => Reading(
    bookId: Json.text(json['book_id']),
    chapterId: Json.text(json['chapter_id']),
    chapterIndex: Json.integer(json['chapter_index']),
    updatedAt: Json.date(json['updated_at']),
    book: json['book'] is JsonMap ? story(json['book']) : Story.unknown,
  );

  @override
  ChapterContent chapterContent(JsonMap json, {required String fallbackId}) {
    final raw = Json.text(json['content']);
    final name = Json.text(json['name']);
    return ChapterContent(
      id: Json.text(json['id'], or: fallbackId),
      bookId: Json.text(json['book_id']),
      name: name,
      index: Json.integer(json['index']),
      paragraphs: raw.isEmpty
          ? const []
          : MetruyenCvCrypto.decryptParagraphs(raw, title: name),
      isLocked:
          Json.flag(json['is_locked']) ||
          Json.integer(json['unlock_price']) > 0,
      nextId: chapterId(json['next']),
      prevId: chapterId(json['previous']),
    );
  }

  /// Thể loại trong `books/options`: `filter.genres` là **map nhóm**
  /// (`"1"` = truyện nam, `"2"` = truyện nữ), mỗi nhóm mới tới `data` dạng
  /// `{id: tên}` — khác hẳn endpoint list nên phải bóc riêng.
  /// Gộp cả hai nhóm thành một danh sách cho menu "Thể loại".
  List<Category> genresFromOptions(dynamic data) {
    final groups = _at(data, ['filter', 'genres']);
    if (groups is! Map) return const [];
    return [
      for (final group in groups.values)
        if (_at(group, ['data']) case final Map entries)
          for (final e in entries.entries)
            Category(id: e.key.toString(), name: Json.text(e.value), slug: ''),
    ];
  }

  /// Lần theo chuỗi khoá trong JSON lồng nhau; gặp khoá lạ -> `null`.
  static dynamic _at(dynamic json, List<String> path) {
    dynamic node = json;
    for (final key in path) {
      if (node is! Map) return null;
      node = node[key];
    }
    return node;
  }

  /// `next`/`previous` có thể là **số** hoặc **object** `{id, index}`.
  /// Từng gây `CastError` -> chương trắng, nên chấp nhận cả hai.
  static String? chapterId(dynamic v) {
    if (v is num) return v.toInt().toString();
    if (v is Map && v['id'] != null) return v['id'].toString();
    return null;
  }

  /// Poster nhiều cỡ `{default, 600, 300, 150}` — ưu tiên cỡ vừa.
  static String? _posterUrl(dynamic json) {
    if (json is! Map) return Json.httpUrl(json);
    for (final k in ['600', '300', 'default', '150']) {
      final url = Json.httpUrl(json[k]);
      if (url != null) return url;
    }
    return Json.httpUrl(json.values.toList());
  }

  static String _author(dynamic author) {
    final first = _firstOf(author);
    if (first is Map) return Json.text(first['name'], or: 'Đang cập nhật');
    return Json.text(first, or: 'Đang cập nhật');
  }

  /// Id tác giả cho dải "Cùng tác giả" — chỉ có khi request nạp kèm quan hệ
  /// (`include=author,...`); danh sách trần trả `author: null`.
  static String _authorId(dynamic author) {
    final first = _firstOf(author);
    return first is Map ? Json.text(first['id']) : '';
  }

  /// `creator` là người **đăng** truyện, luôn là object `{id, name, avatar}`.
  static Uploader? _uploader(dynamic creator) {
    if (creator is! Map) return null;
    final id = Json.text(creator['id']);
    if (id.isEmpty) return null;
    return Uploader(id: id, name: Json.text(creator['name'], or: 'Ẩn danh'));
  }

  /// `author` lúc là list, lúc là object -> quy về một phần tử.
  static dynamic _firstOf(dynamic v) {
    if (v is! List) return v;
    return v.isEmpty ? null : v.first;
  }

  static List<String> _genres(dynamic raw) => (raw is List ? raw : const [])
      .map((e) => Json.text(e is Map ? e['name'] : e))
      .where((e) => e.isNotEmpty)
      .toList();
}
