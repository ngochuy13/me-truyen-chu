import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [TruyenTvParser] cào ra sang model của app.
///
/// Nguồn cào từ HTML + endpoint `/chapter-list` (JSON) nên khoá là do parser /
/// backend tự đặt — giữ mapper mỏng, mọi việc nặng nằm ở parser.
class TruyenTvMapper extends SourceMapper {
  const TruyenTvMapper();

  @override
  Story story(JsonMap json) => Story(
    id: Json.text(json['id']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
    synopsis: Json.text(json['synopsis']),
    author: Json.text(json['author'], or: 'Đang cập nhật'),
    statusName: Json.text(json['status']),
    latestIndex: Json.integer(json['latest']),
    viewCount: Json.integer(json['views']),
    poster: Poster(url: Json.httpUrl(json['cover'])),
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
  );

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']), // slug trang `/the-loai/`
    name: Json.text(json['name']),
    slug: Json.text(json['id']),
  );

  /// Chương từ endpoint `/chapter-list` — chỉ có tên + số thứ tự.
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
      isLocked: false, // đọc chay, không có chương khoá
      nextId: _nullable(json['next_id']),
      prevId: _nullable(json['prev_id']),
    );
  }

  /// Nguồn đọc chay: không đăng nhập / không đồng bộ -> hai hàm này không có
  /// đường nào được gọi tới.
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
