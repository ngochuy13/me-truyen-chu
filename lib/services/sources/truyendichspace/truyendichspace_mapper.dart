import '../../../models/app_user.dart';
import '../../../models/category.dart';
import '../../../models/chapter.dart';
import '../../../models/chapter_content.dart';
import '../../../models/reading.dart';
import '../../../models/story.dart';
import '../../json.dart';
import '../../source/html_text.dart';
import '../../source/source_mapper.dart';
import 'truyendichspace_parser.dart';
import 'truyendichspace_site.dart';

/// Dịch JSON của `truyendich.space/api` (FastAPI, snake_case) sang model app.
///
/// Id truyện là **slug**; id chương là `{slug}/chuong-{n}` — API chương không
/// trả slug truyện nên backend phải gắn `book_id` vào từng mục trước khi map
/// (xem [chapterList]). Bìa là đường dẫn tương đối -> [TruyenDichSpaceSite]
/// nối host.
class TruyenDichSpaceMapper extends SourceMapper {
  const TruyenDichSpaceMapper({required this.site});

  final TruyenDichSpaceSite site;

  @override
  Story story(JsonMap json) {
    final slug = Json.text(json['slug']);
    final latest = Json.integer(json['latest_chapter_number']);
    final author = json['author_rel'];
    return Story(
      id: slug,
      name: Json.text(json['title']),
      slug: slug,
      synopsis: _synopsis(json),
      author: Json.text(json['author'], or: 'Đang cập nhật'),
      authorId: author is JsonMap ? Json.text(author['slug']) : '',
      statusName: _statusName(json['status']),
      latestIndex: latest,
      chapterCount: latest,
      viewCount: Json.integer(json['view']),
      newChapAt: Json.date(json['updated_at']),
      genres: _names(json['categories']),
      poster: Poster(url: site.coverUrl(Json.text(json['image_url']))),
    );
  }

  @override
  Category category(JsonMap json) => Category(
    // Bộ lọc `/api/explore` nhận **slug**, không nhận id số.
    id: Json.text(json['slug']),
    name: Json.text(json['name']),
    slug: Json.text(json['slug']),
  );

  /// Mục chương đã được gắn `book_id` (slug truyện) bởi [chapterList].
  @override
  Chapter chapter(JsonMap json) {
    final index = Json.integer(json['chapter_number']);
    return Chapter(
      id: '${Json.text(json['book_id'])}/chuong-$index',
      name: TruyenDichSpaceParser.chapterName(index, Json.text(json['title'])),
      index: index,
      wordCount: 0,
      viewCount: 0,
      isLocked: false,
    );
  }

  @override
  ChapterNavItem chapterNav(JsonMap json) =>
      ChapterNavItem.fromChapter(chapter(json));

  /// `items` của `/api/novels/{slug}/chapters` -> chương, gắn [slug] vào id.
  List<Chapter> chapterList(dynamic items, {required String slug}) => [
    for (final item in Json.objects(items)) chapter({...item, 'book_id': slug}),
  ];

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

  /// Chi tiết có `description` (HTML `<p>`); mục danh sách thì `description`
  /// là `null`, giới thiệu nằm trong từng bản (`editions[].description`).
  static String _synopsis(JsonMap json) {
    final own = Json.text(json['description']);
    final raw = own.isNotEmpty
        ? own
        : Json.objects(json['editions'])
              .map((e) => Json.text(e['description']))
              .firstWhere((d) => d.isNotEmpty, orElse: () => '');
    return HtmlText.paragraphs(raw).join('\n');
  }

  static String _statusName(dynamic v) => switch (Json.text(v)) {
    'ongoing' => 'Đang ra',
    'completed' => 'Hoàn thành',
    _ => '',
  };

  static List<String> _names(dynamic raw) => Json.objects(
    raw,
  ).map((e) => Json.text(e['name'])).where((e) => e.isNotEmpty).toList();

  static String? _nullable(dynamic v) {
    final s = Json.text(v);
    return s.isEmpty ? null : s;
  }
}
