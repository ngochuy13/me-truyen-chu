import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [TruyenKimDungParser] cào sang model của app.
class TruyenKimDungMapper extends SourceMapper {
  final String baseUrl;

  const TruyenKimDungMapper({required this.baseUrl});

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug'], or: Json.text(json['id'])),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Kim Dung'),
    statusName: Json.text(json['status']),
    latestIndex: Json.integer(json['latest']),
    chapterCount: Json.integer(json['chapterCount']),
    viewCount: Json.integer(json['viewCount']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: _abs(json['cover'])),
  );

  /// Ảnh bìa có thể là đường tương đối (`/public/uploads/...`) — nối gốc site.
  String _abs(dynamic v) {
    final s = Json.text(v);
    if (s.isEmpty) return '';
    return s.startsWith('http') ? s : '$baseUrl$s';
  }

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
      // Id chương chứa sẵn bookId (`{slug}/hoi-{n}-{slug}`) — lấy phần đầu.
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

  static String? _nullable(dynamic v) {
    final s = Json.text(v);
    return s.isEmpty ? null : s;
  }
}
