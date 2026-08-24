import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [EtruyenParser] cào sang model của app.
class EtruyenMapper extends SourceMapper {
  final String baseUrl;

  const EtruyenMapper({required this.baseUrl});

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug'], or: Json.text(json['id'])),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    statusName: _status(Json.text(json['status'])),
    latestIndex: Json.integer(json['latest']),
    chapterCount: Json.integer(json['total'], or: Json.integer(json['latest'])),
    viewCount: Json.integer(json['views']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(
      url: Json.httpUrl(json['cover']) ?? _abs(Json.text(json['cover'])),
    ),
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
      // Id chương chứa sẵn slug truyện (`{slug}/chuong-{n}`).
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

  @override
  AppUser user(JsonMap json) =>
      throw UnsupportedError('nguồn này không có tài khoản');

  @override
  Reading reading(JsonMap json) =>
      throw UnsupportedError('nguồn này không đồng bộ tiến độ đọc');

  String _status(String raw) =>
      raw.toLowerCase().contains('hoàn') ? 'Hoàn thành' : 'Đang ra';

  String? _abs(dynamic v) {
    final s = Json.text(v);
    if (s.isEmpty || s.startsWith('http') || s.startsWith('//')) {
      return s.isEmpty ? null : (s.startsWith('//') ? 'https:$s' : s);
    }
    final root = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return '$root${s.replaceFirst(RegExp(r'^/'), '')}';
  }

  static String? _nullable(dynamic v) {
    final s = Json.text(v);
    return s.isEmpty ? null : s;
  }
}
