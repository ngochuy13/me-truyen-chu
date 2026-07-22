import '../../models/app_user.dart';
import '../../models/category.dart';
import '../../models/chapter.dart';
import '../../models/chapter_content.dart';
import '../../models/reading.dart';
import '../../models/story.dart';
import '../json.dart';

/// Dịch JSON **thô của một nguồn** sang model dùng chung của app.
///
/// Tách khỏi model là có chủ ý: model chỉ còn là dữ liệu thuần, không biết gì
/// về nguồn nào. Thêm nguồn mới = viết thêm một mapper, **không** đụng vào
/// `models/`. (Trước đây mỗi model phải đẻ thêm một factory `fromXxx` cho từng
/// nguồn — thêm nguồn thứ ba là phải sửa cả sáu file model.)
abstract class SourceMapper {
  const SourceMapper();

  Story story(JsonMap json);
  Category category(JsonMap json);
  Chapter chapter(JsonMap json);
  ChapterNavItem chapterNav(JsonMap json);
  AppUser user(JsonMap json);
  Reading reading(JsonMap json);

  /// Nội dung chương — gồm cả việc giải mã, vì mỗi nguồn mã hoá một kiểu.
  ChapterContent chapterContent(JsonMap json, {required String fallbackId});

  // ---- Tiện ích dùng chung cho mọi mapper (endpoint nào cũng trả mảng) ----

  List<Story> stories(dynamic data) => Json.list(data, story);
  List<Category> categories(dynamic data) => Json.list(data, category);
  List<Chapter> chapters(dynamic data) => Json.list(data, chapter);
  List<ChapterNavItem> chapterNavs(dynamic data) => Json.list(data, chapterNav);
  List<Reading> readings(dynamic data) => Json.list(data, reading);
}
