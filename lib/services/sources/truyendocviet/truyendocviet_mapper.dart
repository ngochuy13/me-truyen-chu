import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [TruyenDocVietParser] chuẩn hoá sang model của app.
///
/// Bìa site trả đường tương đối (`/uploads/...`) nên mapper giữ [baseUrl] để
/// gắn thành URL đủ — ngoài ra giữ mỏng, việc nặng ở parser.
class TruyenDocVietMapper extends SourceMapper {
  final String baseUrl;

  const TruyenDocVietMapper({required this.baseUrl});

  @override
  Story story(JsonMap json) => Story(
    // Id truyện = slug (chi tiết & chương đọc theo slug). Id số chỉ để gọi
    // `/chapters/listByBook`, backend quy ra từ slug.
    id: Json.text(json['slug']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    authorId: Json.text(json['authorId']),
    statusName: Json.text(json['status']),
    latestIndex: Json.integer(json['latest']),
    newChapAt: json['newChapAt'] is DateTime ? json['newChapAt'] : null,
    chapterCount: Json.integer(json['latest']),
    viewCount: Json.integer(json['views']),
    bookmarkCount: Json.integer(json['follows']),
    isVip: Json.flag(json['isVip']),
    poster: Poster(url: _abs(json['cover'])),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
  );

  @override
  Chapter chapter(JsonMap json) => Chapter(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    index: Json.integer(json['index']),
    wordCount: 0,
    viewCount: 0,
    isLocked: false,
  );

  @override
  ChapterNavItem chapterNav(JsonMap json) => ChapterNavItem(
    id: Json.text(json['id']),
    number: Json.integer(json['index']),
    isLocked: false,
    name: Json.text(json['name']),
  );

  @override
  ChapterContent chapterContent(JsonMap json, {required String fallbackId}) {
    final id = Json.text(json['id'], or: fallbackId);
    return ChapterContent(
      id: id,
      // Id chương mang sẵn slug truyện (`{slug}/{chapterId}`).
      bookId: id.split('/').first,
      name: Json.text(json['name']),
      index: Json.integer(json['index']),
      paragraphs:
          (json['paragraphs'] as List?)?.map(Json.text).toList() ?? const [],
      isLocked: Json.flag(json['isLocked']),
      nextId: _nullable(json['next_id']),
      prevId: _nullable(json['prev_id']),
    );
  }

  /// Thành viên từ `TruyenDocVietAccountParser.member`. Site không có ảnh đại
  /// diện, cấp hay hạng -> chỉ nêu VIP.
  @override
  AppUser user(JsonMap json) {
    final isVip = Json.flag(json['isVip']);
    return AppUser(
      id: Json.text(json['id']),
      name: Json.text(json['name'], or: 'Thành viên'),
      email: Json.text(json['email']),
      avatar: null,
      level: 0,
      rank: isVip ? 'VIP' : 'Thành viên',
      isPremium: isVip,
    );
  }

  /// Không đồng bộ tiến độ đọc (`readingSync: false`) -> không có đường nào
  /// gọi tới.
  @override
  Reading reading(JsonMap json) =>
      throw UnsupportedError('nguồn này không đồng bộ tiến độ đọc');

  String? _abs(dynamic v) {
    final s = Json.text(v);
    if (s.isEmpty || s.startsWith('http')) return s.isEmpty ? null : s;
    final root = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return '$root${s.replaceFirst(RegExp(r'^/'), '')}';
  }

  static String? _nullable(dynamic v) {
    final s = Json.text(v);
    return s.isEmpty ? null : s;
  }
}
