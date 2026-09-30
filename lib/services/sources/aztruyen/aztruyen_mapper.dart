import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [AzTruyenListParser] / [AzTruyenParser] cào ra sang model
/// của app.
///
/// Id truyện là `{slug}-{id}`; id chương là `{slug}-{id}/{slug-chương}-{idChương}`.
/// Bìa site trả URL đầy đủ (`/images/...webp`) nên giữ nguyên. "Tác giả" của
/// site thật ra là tài khoản người đăng — map vào [Story.authorId] vì trang
/// `/tac-gia/{tên}/` liệt kê đúng truyện của tài khoản đó.
class AzTruyenMapper extends SourceMapper {
  const AzTruyenMapper();

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    authorId: Json.text(json['author_id']),
    statusName: Json.text(json['status']),
    latestIndex: Json.integer(json['latest']),
    chapterCount: Json.integer(json['chapters']),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: Json.text(json['cover'])),
    viewCount: Json.integer(json['views']),
    voteCount: Json.integer(json['votes']),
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
        // Id chương mang `{slug}-{id}/...` -> bookId là phần đầu id.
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
