import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [IdtruyenParser] cào ra sang model của app.
///
/// Bìa nguồn này đã là URL tuyệt đối (`https://static.truyenfull.vision/...`
/// hoặc chính `idtruyen.com`), parser đã lọc về `.jpg` gốc — mapper không cần
/// dựng URL.
class IdtruyenMapper extends SourceMapper {
  const IdtruyenMapper();

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug'], or: Json.text(json['id'])),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    statusName: _status(Json.text(json['status'])),
    latestIndex: Json.integer(json['latest']),
    chapterCount: 0,
    viewCount: Json.integer(json['viewCount']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: Json.httpUrl(json['cover'])),
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug'], or: Json.text(json['id'])),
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
      // Id chương chứa sẵn slug truyện (`{slug}/{tên}-chuong-{n}-...`).
      bookId: id.split('/').first,
      name: Json.text(json['name']),
      index: Json.integer(json['index']),
      paragraphs:
          (json['paragraphs'] as List?)?.map(Json.text).toList() ?? const [],
      isLocked: false,
      nextId: _nullable(json['next_id']),
      prevId: _nullable(json['prev_id']),
    );
  }

  /// Nguồn đọc chay: không tài khoản / không đồng bộ -> không có đường gọi tới.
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

  String _status(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('hoàn thành') || s.contains('full')) return 'Hoàn thành';
    if (s.contains('đang ra') || s.contains('ongoing')) return 'Đang ra';
    return raw.trim();
  }
}
