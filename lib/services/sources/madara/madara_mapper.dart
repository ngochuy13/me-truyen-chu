import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [`MadaraParser`](madara_parser.dart) cào ra sang model app.
///
/// Giữ [baseUrl] để gắn bìa tương đối (`/wp-content/...`) thành URL đủ. Trạng
/// thái nguồn trả chữ tiếng Anh (`OnGoing`/`Completed`) -> chuẩn hoá thành chữ
/// của app (Đang ra / Hoàn thành).
class MadaraMapper extends SourceMapper {
  final String baseUrl;
  final Map<String, String> ongoing;
  final Map<String, String> completed;

  const MadaraMapper({
    required this.baseUrl,
    this.ongoing = const {
      'OnGoing': 'Đang ra',
      'Ongoing': 'Đang ra',
      'Đang ra': 'Đang ra',
      'Dang ra': 'Đang ra',
    },
    this.completed = const {
      'Completed': 'Hoàn thành',
      'Hoàn thành': 'Hoàn thành',
      'Hoàn Thành': 'Hoàn thành',
      'Full': 'Hoàn thành',
    },
  });

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug'], or: Json.text(json['id'])),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    authorId: Json.text(json['authorId']),
    statusName: _status(Json.text(json['status'])),
    latestIndex: Json.integer(json['latest']),
    chapterCount: Json.integer(
      json['chapters'],
      or: Json.integer(json['latest']),
    ),
    viewCount: Json.integer(json['views']),
    bookmarkCount: Json.integer(json['follows']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(
      url: _abs(Json.httpUrl(json['cover']) ?? Json.text(json['cover'])),
    ),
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
      // Id chương mang sẵn id truyện (`{bookId}/{n}`).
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

  @override
  AppUser user(JsonMap json) =>
      throw UnsupportedError('nguồn Madara không có tài khoản');

  @override
  Reading reading(JsonMap json) =>
      throw UnsupportedError('nguồn Madara không đồng bộ tiến độ đọc');

  String _status(String raw) {
    if (completed.containsKey(raw)) return completed[raw]!;
    if (ongoing.containsKey(raw)) return ongoing[raw]!;
    return raw;
  }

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
