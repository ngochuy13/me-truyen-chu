import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../api_types.dart';
import 'metruyenchu_crypto.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch JSON của `api-app.metruyenchu.co` (Node/Mongo, camelCase, id `_id`).
class MetruyenChuMapper extends SourceMapper {
  const MetruyenChuMapper();

  @override
  Story story(JsonMap json) {
    final latest = Json.integer(json['lastChapter']);
    return Story(
      id: Json.text(json['_id']),
      name: Json.text(json['name']),
      slug: Json.text(json['slugId']),
      synopsis: Json.text(
        json['description'],
        or: Json.text(json['shortDescription']),
      ),
      author: _author(json['author']),
      authorId: _authorId(json['author']),
      statusName: _statusLabel(json['status']?.toString()),
      latestIndex: latest,
      newChapAt: Json.date(json['updatedAt']),
      publishedAt: Json.date(json['createdAt']),
      poster: Poster(url: Json.httpUrl(json['cover'])),
      chapterCount: latest, // nguồn không trả tổng riêng; latest ≈ tổng
      viewCount: Json.integer(json['totalViews']),
      reviewScore: json['rate'] is Map
          ? Json.decimal((json['rate'] as Map)['avg'])
          : Json.decimal(json['rate']),
      bookmarkCount: Json.integer(json['followers']),
      genres: _genres(json['categories']),
    );
  }

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['_id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slugId']),
    totalBooks: Json.integer(json['totalBooks']),
  );

  @override
  Chapter chapter(JsonMap json) => Chapter(
    id: Json.text(json['_id']),
    name: Json.text(json['name']),
    index: Json.integer(json['number']),
    wordCount: Json.integer(json['wordCount']),
    viewCount: Json.integer(json['totalViews']),
    isLocked: Json.flag(json['isLock']) || Json.integer(json['price']) > 0,
  );

  @override
  ChapterNavItem chapterNav(JsonMap json) => ChapterNavItem(
    id: Json.text(json['value'] ?? json['_id']),
    number: Json.integer(json['number']),
    isLocked: Json.flag(json['isLock']),
  );

  @override
  AppUser user(JsonMap json) => AppUser(
    id: Json.text(json['_id'] ?? json['id']),
    name: Json.text(json['displayName'] ?? json['name']),
    email: Json.text(json['email']),
    avatar: Json.httpUrl(json['avatarUrl'] ?? json['avatar']),
    level: Json.integer(json['level']),
    rank: Json.text(json['rank']),
    isPremium: Json.flag(json['isVip']) || json['expirePremiumAt'] != null,
  );

  /// Mục "đang đọc": bản ghi `reading-state` kèm `book` rút gọn và
  /// `currentChapterData` (chương đang đọc dở).
  @override
  Reading reading(JsonMap json) {
    final book = json['book'];
    final chapter = json['currentChapterData'] ?? json['chapter'];
    return Reading(
      bookId: Json.text(json['bookId'] ?? (book is Map ? book['_id'] : null)),
      chapterId: Json.text(
        json['chapterId'] ?? (chapter is Map ? chapter['_id'] : null),
      ),
      chapterIndex: Json.integer(
        json['currentChapter'] ?? (chapter is Map ? chapter['number'] : null),
      ),
      updatedAt: Json.date(json['lastReadAt'] ?? json['updatedAt']),
      book: book is JsonMap ? story(book) : Story.unknown,
    );
  }

  @override
  ChapterContent chapterContent(JsonMap json, {required String fallbackId}) {
    return _build(json, fallbackId: fallbackId);
  }

  /// Bản đồng bộ gọi khi nội dung rỗng (chương `isLocked` trả content trống —
  /// không cần isolate); có nội dung thật thì giải mã trong isolate.
  Future<ChapterContent> _asyncContent(
    JsonMap json, {
    required String fallbackId,
  }) async {
    final raw = Json.text(json['content']);
    final paragraphs = raw.isEmpty
        ? const <String>[]
        : await MetruyenChuCrypto.decryptParagraphsAsync(raw);
    return _assemble(json, fallbackId: fallbackId, paragraphs: paragraphs);
  }

  ChapterContent _build(JsonMap json, {required String fallbackId}) {
    final raw = Json.text(json['content']);
    final paragraphs = raw.isEmpty ? const <String>[] : _decrypt(raw);
    return _assemble(json, fallbackId: fallbackId, paragraphs: paragraphs);
  }

  ChapterContent _assemble(
    JsonMap json, {
    required String fallbackId,
    required List<String> paragraphs,
  }) {
    return ChapterContent(
      id: Json.text(json['_id'], or: fallbackId),
      bookId: Json.text(json['bookId']),
      name: Json.text(json['name']),
      index: Json.integer(json['number']),
      paragraphs: paragraphs,
      isLocked:
          Json.flag(json['isLock']) ||
          (json['isUserUnlocked'] == false && Json.integer(json['price']) > 0),
    );
  }

  @override
  Future<ChapterContent> chapterContentAsync(
    JsonMap json, {
    required String fallbackId,
  }) => _asyncContent(json, fallbackId: fallbackId);

  static List<String> _decrypt(String raw) {
    try {
      return MetruyenChuCrypto.decryptParagraphs(raw);
    } catch (_) {
      throw const ApiException('Không giải mã được nội dung chương.');
    }
  }

  static String _author(dynamic author) {
    final first = Json.first(author);
    if (first is Map) return Json.text(first['name'], or: 'Đang cập nhật');
    return Json.text(first, or: 'Đang cập nhật');
  }

  /// Id tác giả cho dải "Cùng tác giả". Nguồn dùng ObjectId (`_id`) và **dùng
  /// lại** id đó cho mọi truyện của cùng một người — nên lọc theo id là đúng.
  static String _authorId(dynamic author) {
    final first = Json.first(author);
    return first is Map ? Json.text(first['_id']) : '';
  }

  static List<String> _genres(dynamic raw) => (raw is List ? raw : const [])
      .map((e) => Json.text(e is Map ? e['name'] : e))
      .where((e) => e.isNotEmpty)
      .toList();

  /// `UPDATING` / `COMPLETED` -> nhãn tiếng Việt.
  static String _statusLabel(String? status) => switch (status?.toUpperCase()) {
    'UPDATING' => 'Đang ra',
    'COMPLETED' || 'FULL' => 'Hoàn thành',
    'DROP' || 'PAUSED' => 'Tạm dừng',
    null || '' => '',
    final s => s[0] + s.substring(1).toLowerCase(),
  };
}
