import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/source_mapper.dart';

/// Dịch `JsonMap` do [MetruyenHotVNParser] cào ra sang model của app.
///
/// Nguồn bảng/lưới nên hai khoá danh sách (`id/slug/name/cover`) là chung;
/// mapper mỏng, không cần [baseUrl] vì ảnh bìa đã là URL tuyệt đối
/// (`https://img.metruyenhotvn.com/...`).
class MetruyenHotVNMapper extends SourceMapper {
  final String baseUrl;

  const MetruyenHotVNMapper({required this.baseUrl});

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
    viewCount: 0,
    genres: (json['genres'] as List?)?.map(Json.text).toList() ?? const [],
    poster: Poster(url: _abs(Json.text(json['cover']))),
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
      bookId: id.split('/').first,
      name: Json.text(json['name']),
      index: Json.integer(json['index']),
      paragraphs:
          (json['paragraphs'] as List?)?.map(Json.text).toList() ?? const [],
      isLocked: false,
      nextId: null,
      prevId: null,
    );
  }

  /// Nguồn đọc chay: không tài khoản / không đồng bộ -> không có đường gọi tới.
  @override
  AppUser user(JsonMap json) =>
      throw UnsupportedError('nguồn này không có tài khoản');

  @override
  Reading reading(JsonMap json) =>
      throw UnsupportedError('nguồn này không đồng bộ tiến độ đọc');

  // Bìa nguồn này là URL tuyệt đối (`https://img.metruyenhotvn.com/...`); giữ
  // baseUrl cho khớp mapper nguồn khác và phòng khi nguồn đổi sang bìa tương đối.
  String? _abs(String s) {
    if (s.isEmpty || s.startsWith('http')) return s.isEmpty ? null : s;
    final root = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return '$root${s.replaceFirst(RegExp(r'^/'), '')}';
  }

  String _status(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('hoàn thành') || s.contains('full')) return 'Hoàn thành';
    if (s.contains('đang ra') || s.contains('ongoing')) return 'Đang ra';
    return raw.trim();
  }
}
