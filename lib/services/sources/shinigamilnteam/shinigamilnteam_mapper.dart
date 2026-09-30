import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';
import 'shinigamilnteam_site.dart';

/// Dịch `JsonMap` do [ShinigamiLnParser] cào ra sang model của app.
///
/// Id truyện/chương là `{id}-{slug}` của site. Bìa site trả đường dẫn tương
/// đối -> [ShinigamiLnSite.coverUrl] dựng URL tuyệt đối.
class ShinigamiLnMapper extends SourceMapper {
  const ShinigamiLnMapper({required this.site});

  final ShinigamiLnSite site;

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    synopsis: Json.text(json['synopsis']),
    // Tác giả chỉ là chữ trơn (site không có trang tác giả) -> không map
    // `authorId`, dải "Cùng tác giả" tự ẩn.
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    statusName: Json.text(json['status']),
    latestIndex: 0,
    chapterCount: Json.integer(json['chapters']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: site.coverUrl(Json.text(json['cover']))),
    viewCount: Json.integer(json['views']),
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['id']),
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
  ChapterContent chapterContent(JsonMap json, {required String fallbackId}) =>
      ChapterContent(
        id: Json.text(json['id'], or: fallbackId),
        bookId: Json.text(json['book_id']),
        name: Json.text(json['name']),
        index: Json.integer(json['index']),
        paragraphs:
            (json['paragraphs'] as List?)?.map(Json.text).toList() ?? const [],
        isLocked: false,
        nextId: _nullable(json['next_id']),
        prevId: _nullable(json['prev_id']),
      );

  /// Nguồn đọc chay: không tài khoản, không đồng bộ tiến độ.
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
