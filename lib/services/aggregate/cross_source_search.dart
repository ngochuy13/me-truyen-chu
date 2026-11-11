import 'dart:async';
import 'dart:math' as math;

import '../../models/story.dart';
import '../../utils/vietnamese.dart';
import '../source/novel_source.dart';
import 'source_api_pool.dart';
import 'story_merge.dart';

/// Ngoặc mà các site hay dùng để gắn đuôi vào tên truyện ("【 Thẻ Bài Đóng
/// Vai 】", "(Bản Dịch)", "[Full]") — mỗi site gắn một kiểu, nên so tên phải
/// bỏ chúng đi.
final RegExp _kBracketed = RegExp(
  r'[\(\[\{【「『（〔〖][^\)\]\}】」』）〕〗]*[\)\]\}】」』）〕〗]',
);

/// Tên "lõi" của truyện: bỏ các đoạn trong ngoặc. Bỏ xong mà rỗng (tên toàn
/// nằm trong ngoặc) thì giữ tên gốc.
String coreTitle(String name) {
  final core = name
      .replaceAll(_kBracketed, ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  final trimmed = core.trim();
  return trimmed.isEmpty ? name.trim() : trimmed;
}

/// Hai bản có phải **cùng một truyện** không: tên trùng (nguyên văn hoặc sau
/// khi bỏ đuôi trong ngoặc) và tác giả không mâu thuẫn — cùng luật với
/// [StoryFingerprint.matches] mà trang chủ dùng để gộp thẻ.
bool isSameStory(Story a, Story b) {
  final fa = StoryFingerprint.of(a);
  final fb = StoryFingerprint.of(b);
  if (fa.isBlank || fb.isBlank) return false;
  if (fa.matches(fb)) return true;
  final ca = StoryFingerprint(
    name: foldForMatch(coreTitle(a.name)),
    author: fa.author,
  );
  final cb = StoryFingerprint(
    name: foldForMatch(coreTitle(b.name)),
    author: fb.author,
  );
  return !ca.isBlank && ca.matches(cb);
}

/// Số chương "nhìn thấy được" của một bản — kết quả tìm kiếm có nguồn chỉ trả
/// số chương mới nhất, có nguồn chỉ trả tổng.
int chapterTotal(Story s) => math.max(s.chapterCount, s.latestIndex);

/// Một lượt dò: còn bao nhiêu nguồn chưa trả lời, và các bản đã thấy.
class CrossSourceProgress {
  final int total;
  final int done;
  final List<Story> found;

  const CrossSourceProgress({
    required this.total,
    required this.done,
    required this.found,
  });

  bool get finished => done >= total;
}

/// Đi tìm **đúng truyện đang xem** ở các nguồn khác (đang bật, có tìm kiếm).
///
/// Mỗi nguồn chỉ gọi trang 1 của ô tìm theo tên lõi, lấy bản đầu tiên khớp
/// [isSameStory]. Siết [concurrency] request cùng lúc + [timeout] mỗi nguồn để
/// một site ì không giữ cả lượt; nguồn lỗi thì im lặng bỏ qua. Kết quả nhớ
/// trong phiên ([ttl]) — mở đi mở lại một truyện không bắn lại vài chục request.
class CrossSourceSearch {
  CrossSourceSearch({
    required this.pool,
    this.concurrency = 4,
    this.timeout = const Duration(seconds: 10),
  });

  final SourceApiPool pool;
  final int concurrency;
  final Duration timeout;

  static const ttl = Duration(minutes: 15);
  static final Map<String, ({DateTime at, List<Story> found})> _cache = {};

  /// Xoá nhớ đệm phiên (test, hoặc nút "Tìm lại").
  static void forget(Story story) => _cache.remove(_key(story));

  static String _key(Story s) =>
      '${foldForMatch(coreTitle(s.name))}|${foldForMatch(s.author)}';

  /// Dò [story] trên [sources] (trừ [skipSourceIds] — nguồn đang xem và các
  /// bản đã biết). Phát tiến độ sau mỗi nguồn trả lời; lượt cuối có
  /// `finished == true`.
  Stream<CrossSourceProgress> find(
    Story story, {
    required List<NovelSource> sources,
    Set<String> skipSourceIds = const {},
  }) async* {
    final targets = [
      for (final s in sources)
        if (s.capabilities.search && !skipSourceIds.contains(s.id)) s,
    ];
    final cached = _cache[_key(story)];
    if (cached != null && DateTime.now().difference(cached.at) < ttl) {
      final hits = [
        for (final s in cached.found)
          if (!skipSourceIds.contains(s.sourceId)) s,
      ];
      yield CrossSourceProgress(total: 0, done: 0, found: hits);
      return;
    }

    final found = <Story>[];
    var done = 0;
    yield CrossSourceProgress(total: targets.length, done: 0, found: const []);
    final query = coreTitle(story.name);
    for (var i = 0; i < targets.length; i += concurrency) {
      final batch = targets.sublist(
        i,
        math.min(i + concurrency, targets.length),
      );
      final results = await Future.wait(
        batch.map((s) => _probe(s, query, story)),
      );
      for (final hit in results) {
        done++;
        if (hit != null) found.add(hit);
      }
      yield CrossSourceProgress(
        total: targets.length,
        done: done,
        found: List.unmodifiable(found),
      );
    }
    _cache[_key(story)] = (at: DateTime.now(), found: List.unmodifiable(found));
  }

  Future<Story?> _probe(NovelSource source, String query, Story story) async {
    try {
      final list = await pool
          .forSource(source)
          .searchStories(query)
          .timeout(timeout);
      for (final s in list) {
        if (isSameStory(s, story)) return s.withOrigin(source.id);
      }
    } catch (_) {
      // Nguồn chết / chặn / quá hạn: dò tiếp nguồn khác, không làm ồn trang.
    }
    return null;
  }
}
