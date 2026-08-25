import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [TruyenFullzParser] cào ra sang model của app.
///
/// Bìa site trả URL đầy đủ (`https://trfullz.8cache.com/...`) nên giữ nguyên,
/// không cần [baseUrl]; mapper giữ mỏng, việc nặng ở parser.
class TruyenFullzMapper extends SourceMapper {
  const TruyenFullzMapper();

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['id']),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    authorId: Json.text(json['authorId']),
    statusName: Json.text(json['status']),
    latestIndex: Json.integer(json['latest']),
    chapterCount: Json.integer(json['chapters']),
    viewCount: Json.integer(json['views']),
    reviewScore: _score(json),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: Json.text(json['cover'])),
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
      // Id chương mang sẵn slug truyện (`{slug}/{n}`).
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

  /// Nguồn đọc chay, không tài khoản / không đồng bộ.
  @override
  AppUser user(JsonMap json) =>
      throw UnsupportedError('nguồn này không có tài khoản');

  @override
  Reading reading(JsonMap json) =>
      throw UnsupportedError('nguồn này không đồng bộ tiến độ đọc');

  static String? _nullable(dynamic v) {
    final s = Json.text(v);
    return s.isEmpty ? null : s;
  }

  /// Site chấm trên thang 10 → app dùng thang 5.
  static double _score(JsonMap json) =>
      (Json.integer(json['rating']) / 2).clamp(0, 5).toDouble();
}
