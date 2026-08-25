import '../../models/chapter_content.dart';
import '../../services/metruyen_api.dart';

/// Nạp + nhớ nội dung chương trong phiên đọc: tập trung bộ nhớ đệm, đọc
/// offline-first và prefetch chương liền kề. Tách khỏi state để không phình
/// state trình đọc.
class ReaderContentService {
  final MeTruyenApi api;

  /// Hoàn tất mở epub (nếu có) — chờ trước khi thử đọc offline.
  final Future<void> offlineReady;

  /// Trả nội dung chương từ epub, `null` nếu chưa tải.
  final Future<ChapterContent?> Function(String id) offlineChapter;
  final bool Function() isOffline;
  final bool Function() mountedOk;
  final String? Function() nextId;
  final String? Function() prevId;

  final Map<String, ChapterContent> _cache = {};
  static const _maxCached = 12;

  ReaderContentService({
    required this.api,
    required this.offlineReady,
    required this.offlineChapter,
    required this.isOffline,
    required this.mountedOk,
    required this.nextId,
    required this.prevId,
  });

  /// Nhớ nội dung chương trong phiên đọc: đã đọc rồi hoặc đã prefetch thì bấm
  /// "Sau/Trước" hiện ra ngay. Giới hạn số chương để đọc nối tiếp không phình
  /// vô hạn (mỗi chương có thể vài trăm KB).
  void cache(String id, ChapterContent content) {
    _cache[id] = content;
    // Map giữ thứ tự chèn -> bỏ cái cũ nhất khi đầy (LRU đơn giản).
    if (_cache.length > _maxCached) {
      _cache.remove(_cache.keys.first);
    }
  }

  bool contains(String id) => _cache.containsKey(id);

  ChapterContent? get(String id) => _cache[id];

  /// Đọc offline-first: chương đã có trong epub thì lấy thẳng từ file (nhanh +
  /// không tốn mạng), chưa có mới gọi API. Bộ nhớ đệm phiên được ưu tiên trên
  /// hết — chương đã đọc / đã prefetch thì hiện ngay, khỏi chờ mạng.
  Future<ChapterContent> fetch(String id) async {
    final cached = _cache[id];
    if (cached != null) return cached;
    await offlineReady;
    final offline = await offlineChapter(id);
    if (offline != null) {
      // Giữ vào bộ nhớ đệm phiên để mở lại / lật "Sau/Trước" khỏi parse đúp.
      cache(id, offline);
      return offline;
    }
    final content = await api.fetchChapterContent(id);
    cache(id, content);
    return content;
  }

  /// Tải trước chương liền kề (kế tiếp trước tiên) cho chắc đọc nối tiếp không
  /// phải chờ. Chỉ prefetch chương chưa có trong bộ nhớ đệm phiên; bỏ qua khi
  /// đang đọc offline (nội dung đã có sẵn trong file rồi). Lỗi mạng bị nuốt.
  ///
  /// Hai chương (kế + trước) chạy **song song** — không nối đuôi để chương trước
  /// không phải chờ chương kế (thường xuyên lật về đọc lại đoạn đã qua).
  Future<void> prefetchNeighbors() async {
    if (isOffline()) return;
    final next = nextId();
    final prev = prevId();
    // Chỉ prefetch những chương chưa có trong bộ nhớ đệm phiên.
    final targets = <String>[
      if (next != null && !_cache.containsKey(next)) next,
      if (prev != null && !_cache.containsKey(prev)) prev,
    ];
    if (targets.isEmpty) return;
    await Future.wait(
      targets.map((id) async {
        try {
          final content = await api.fetchChapterContent(id);
          if (mountedOk()) cache(id, content);
        } catch (_) {
          // Prefetch không bắt buộc — lỗi thì thôi, "Sau" vẫn hoạt động.
        }
      }),
    );
  }
}
