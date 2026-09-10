import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'api_types.dart';
import '../models/category.dart';
import '../models/story.dart';
import 'epub/epub_paths.dart';

/// Cache bản trang-1 của trang chủ (danh sách truyện + thể loại) theo từng
/// bộ lọc, lưu thành file JSON (một file mỗi nguồn + bộ lọc).
///
/// Mục đích: mở app (hoặc quay lại tab Home) là render **ngay** dữ liệu cũ thay
/// vì vòng quay, rồi mới tải nền về bản mới — "stale-while-revalidate". Nguồn
/// cào HTML chậm (truyenfull family) lợi nhất từ đây.
///
/// Lưu file (không phải [SharedPreferences]) để JSON feed — có thể hàng chục KB
/// với vài bộ lọc — không phình store mà `Prefs.load()` -> `getInstance()` phải
/// deserialize toàn bộ mỗi lần khởi động. Nhờ đó thời gian mở app nhẹ hơn, và
/// FeedCache không chạm tới đường I/O của Prefs nữa.
class FeedCache {
  FeedCache._();

  static final FeedCache instance = FeedCache._();

  /// Tuổi tối đa (phút) coi là *còn hợp lệ* — quá hạn bắt buộc tải mới.
  static const int ttlMinutes = 10;

  /// Quá tuổi này (giây) mà vẫn render được thì tải nền làm mới song song.
  static const int staleSeconds = 60;

  /// Khoá đúng độ dài dùng cho một bộ lọc — ngắn để không phình cache.
  static String _filterKey(StoryFilter f) =>
      '${f.status.name}-${f.sex.name}-${f.sort.name}-${f.category.id}';

  /// Bỏ mọi ký tự không an toàn cho **tên file**.
  ///
  /// Khoá này thành tên file, và Windows cấm `| \ / : * ? " < >` — trước đây
  /// khoá ghép bằng dấu `|` nên trên Windows mọi lần ghi đều ném lỗi, bị `catch`
  /// nuốt mất: cache im lặng không bao giờ chạy, app mở lên là vòng quay dù đã
  /// đọc trang đó phút trước. Id thể loại và id nguồn cũng đi qua đây vì chúng
  /// đến từ backend, có nguồn dùng slug kèm dấu `/`.
  static String _safe(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  /// Khoá cache cho lượt gom **đa nguồn** của trang chủ, thay cho id một nguồn.
  ///
  /// Phụ thuộc đúng tập nguồn đang bật: bật/tắt một nguồn là đổi hẳn nội dung
  /// trang chủ, mà cache cũ vẫn còn hạn thì người dùng tắt nguồn xong vẫn thấy
  /// truyện của nó thêm mười phút nữa.
  ///
  /// Băm bằng FNV-1a viết tay chứ không dùng `Object.hashAll`: khoá này thành
  /// **tên file trên đĩa**, phải cho ra cùng một giá trị ở mọi phiên bản Dart,
  /// không thì mỗi lần nâng SDK là toàn bộ cache thành rác không ai dọn.
  static String scopeKey(Iterable<String> sourceIds) {
    final ids = sourceIds.toList()..sort();
    var hash = 0x811c9dc5;
    for (final unit in ids.join(',').codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return 'all-${ids.length}-${hash.toRadixString(36)}';
  }

  /// Tên file cache của một nguồn + bộ lọc.
  @visibleForTesting
  static String fileNameFor(String sourceId, StoryFilter f) =>
      'feed_v1_${_safe(sourceId)}_${_safe(_filterKey(f))}';

  /// Thư mục chứa file cache. Mặc định là `<thư mục cha của defaultDir>/feed_cache`
  /// (macOS dev: cạnh thư mục `books` của repo; nền tảng khác: cạnh Documents).
  Directory? _dir;

  /// Cho test đặt thư mục tạm (mỗi test một thư mục sạch, không đụng thật).
  @visibleForTesting
  static void useDirectory(Directory d) => instance._dir = d;

  Directory _resolveDir() {
    final d = _dir;
    if (d != null) return d;
    final sep = Platform.pathSeparator;
    final parent = Directory(EpubPaths.defaultDir).parent.path;
    final dir = Directory('$parent${sep}feed_cache')
      ..createSync(recursive: true);
    _dir = dir;
    return dir;
  }

  /// Đọc cache cho nguồn [sourceId] + bộ lọc [f]. `null` nếu chưa có.
  ///
  /// Giải mã JSON + dựng [CachedFeed] toàn danh sách (chục/hàng trăm truyện)
  /// chạy trong isolate riêng — mở app không làm nghẽn UI thread ở payload feed
  /// to nhất, giúp render cache cũ ngay ở frame đầu thật mượt.
  Future<CachedFeed?> read(String sourceId, StoryFilter f) async {
    try {
      final file = File(
        '${_resolveDir().path}${Platform.pathSeparator}'
        '${fileNameFor(sourceId, f)}',
      );
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.isEmpty) return null;
      // Chỉ chuỗi (serializable) qua biên giới isolate; parse xong trả về object.
      return await Isolate.run(
        () => CachedFeed.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    } catch (_) {
      return null; // dữ liệu hỏng -> coi như chưa có
    }
  }

  Future<void> write(
    String sourceId,
    StoryFilter f,
    List<Story> stories,
    List<Category> categories,
  ) async {
    final cached = CachedFeed(
      fetchedAt: DateTime.now(),
      stories: stories,
      categories: categories,
    );
    try {
      // Encode toàn bộ danh sách ra JSON cũng tốn CPU — chạy isolate để không
      // đơ UI ở lần tải nền đầu tiên (payload feed có thể lớn).
      final json = await Isolate.run(() => jsonEncode(cached.toJson()));
      final dir = _resolveDir();
      await File(
        '${dir.path}${Platform.pathSeparator}${fileNameFor(sourceId, f)}',
      ).writeAsString(json);
    } catch (_) {
      // Không ghi được cache cũng chẳng sao — chỉ mất phần "mở nhanh".
    }
  }
}

/// Một lần chụp dữ liệu trang chủ kèm thời điểm tải.
class CachedFeed {
  final DateTime fetchedAt;
  final List<Story> stories;
  final List<Category> categories;

  const CachedFeed({
    required this.fetchedAt,
    required this.stories,
    required this.categories,
  });

  /// Còn được render "ngay" không (chưa quá hạn hoặc trong khoảng stale).
  bool get canRender =>
      DateTime.now().difference(fetchedAt).inMinutes < FeedCache.ttlMinutes;

  /// Đã cũ tới mức cần tải nền làm mới không.
  bool get shouldRefresh =>
      DateTime.now().difference(fetchedAt).inSeconds > FeedCache.staleSeconds;

  // ----- JSON -----
  // Đủ trường để render thẻ danh sách + mở trang chi tiết (chi tiết tự tải đủ).

  Map<String, dynamic> toJson() => {
    'ts': fetchedAt.millisecondsSinceEpoch,
    'stories': [for (final s in stories) _storyToJson(s)],
    'categories': [
      for (final c in categories)
        {'id': c.id, 'name': c.name, 'slug': c.slug, 'total': c.totalBooks},
    ],
  };

  factory CachedFeed.fromJson(Map<String, dynamic> m) => CachedFeed(
    fetchedAt: DateTime.fromMillisecondsSinceEpoch(m['ts'] as int),
    stories: [
      for (final s in (m['stories'] as List? ?? const []))
        _storyFromJson(s as Map<String, dynamic>),
    ],
    categories: [
      for (final c in (m['categories'] as List? ?? const []))
        Category(
          id: c['id']?.toString() ?? '',
          name: c['name']?.toString() ?? '',
          slug: c['slug']?.toString() ?? '',
        ),
    ],
  );
}

Map<String, dynamic> _storyToJson(Story s) => {
  'id': s.id,
  'name': s.name,
  'slug': s.slug,
  'synopsis': s.synopsis,
  'author': s.author,
  'authorId': s.authorId,
  'status': s.statusName,
  'latest': s.latestIndex,
  'cover': s.poster.url,
  'newChapAt': s.newChapAt?.millisecondsSinceEpoch,
  'publishedAt': s.publishedAt?.millisecondsSinceEpoch,
  'views': s.viewCount,
  'rate': s.reviewScore,
  'chapterCount': s.chapterCount,
  'genres': s.genres,
  // Nguồn gốc phải sống sót qua cache: mở lại app mà mất nó thì thẻ nào cũng
  // mở nhầm sang nguồn đang đăng nhập, và huy hiệu "N nguồn" biến mất.
  'source': s.sourceId,
  // Đệ quy đúng một tầng — `Story.mirrors` của các bản phụ luôn rỗng.
  'mirrors': [for (final m in s.mirrors) _storyToJson(m)],
};

Story _storyFromJson(Map<String, dynamic> m) => Story(
  id: m['id']?.toString() ?? '',
  name: m['name']?.toString() ?? '',
  slug: m['slug']?.toString() ?? '',
  synopsis: m['synopsis']?.toString() ?? '',
  author: m['author']?.toString() ?? 'Đang cập nhật',
  statusName: m['status']?.toString() ?? '',
  latestIndex: (m['latest'] as num?)?.toInt() ?? 0,
  chapterCount: (m['chapterCount'] as num?)?.toInt() ?? 0,
  viewCount: (m['views'] as num?)?.toInt() ?? 0,
  reviewScore: (m['rate'] as num?)?.toDouble() ?? 0,
  newChapAt: _dt(m['newChapAt']),
  publishedAt: _dt(m['publishedAt']),
  poster: Poster(url: m['cover']?.toString()),
  authorId: m['authorId']?.toString() ?? '',
  genres: [for (final g in (m['genres'] as List? ?? const [])) g.toString()],
  sourceId: m['source']?.toString() ?? '',
  mirrors: [
    for (final x in (m['mirrors'] as List? ?? const []))
      _storyFromJson(x as Map<String, dynamic>),
  ],
);

DateTime? _dt(Object? ms) =>
    ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int);
