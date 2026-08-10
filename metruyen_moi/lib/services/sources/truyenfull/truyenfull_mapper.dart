import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [TruyenFullParser] cào ra sang model của app.
///
/// Nguồn cào từ HTML nên khoá là **do parser tự đặt** (không phải khoá của một
/// API) — giữ mapper mỏng, mọi thứ khó nằm hết ở parser.
class TruyenFullMapper extends SourceMapper {
  const TruyenFullMapper();

  @override
  Story story(JsonMap json) {
    // `chapters` = tổng số chương, `latest` = số chương mới nhất thấy được.
    // Site nào không ghi tổng thì tổng = 0 ("chưa biết"), và trang chi tiết sẽ
    // tải chương tới khi hết thay vì dừng theo một con số sai.
    final chapters = Json.integer(json['chapters']);
    final latest = Json.integer(json['latest']);
    return Story(
      // Id là đúng path trang truyện (`{slug}.{số}`) -> ghép URL khỏi đoán.
      id: Json.text(json['id']),
      name: Json.text(json['name']),
      slug: Json.text(json['slug']),
      synopsis: Json.text(json['synopsis']),
      author: Json.text(json['author'], or: 'Đang cập nhật'),
      // Id tác giả là slug trang `/tac-gia/{slug}/` -> dải "Cùng tác giả".
      authorId: Json.text(json['author_id']),
      statusName: Json.text(json['status']),
      latestIndex: chapters > 0 ? chapters : latest,
      chapterCount: chapters,
      reviewScore: Json.decimal(json['rating']),
      poster: Poster(url: Json.httpUrl(json['cover'])),
      genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    );
  }

  @override
  Category category(JsonMap json) => Category(
    id: Json.text(json['id']), // slug của trang thể loại
    name: Json.text(json['name']),
    slug: Json.text(json['id']),
  );

  /// Trang danh sách chỉ có tên + số chương; không có số chữ/lượt xem, và
  /// nguồn đọc chay nên không có chương khoá.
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

  /// Nguồn đọc chay: không đăng nhập, không đồng bộ tiến độ (khai trong
  /// `SourceCapabilities`) nên hai hàm này **không có đường nào gọi tới**.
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
