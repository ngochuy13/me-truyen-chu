import 'package:flutter/widgets.dart';

import '../services/api_types.dart';

/// Loader mỗi trang — trả list thô (chưa dedup).
typedef PaginatedPageLoader<T> = Future<List<T>> Function(int page);

/// Điều khiển phân trang dùng chung cho các màn danh sách (home/search/reading):
/// giữ ScrollController + cờ page/loading/hasMore/error, lắng nghe cuộn tới đáy,
/// có guard in-flight + hết-trang, dedup-theo-id, và "thế hệ" để bỏ kết quả của
/// request cũ khi người dùng đổi từ khoá / refresh.
///
/// Màn giữ các side-effect riêng (ghi feed-cache, history, prefetch bìa...) qua
/// hook [onPageLoaded] / [onFirstPageReplaced] để không đổi hành vi từng màn.
class PaginatedListController<T> extends ChangeNotifier {
  final PaginatedPageLoader<T> loadPage;

  /// null => không dedup (mỗi phần tử là duy nhất); không thì bỏ phần tử trùng id.
  final Object? Function(T item)? idOf;

  final ScrollController scroll = ScrollController();
  final List<T> items = [];
  final Set<Object?> _seen = {};

  /// Chạy sau khi một trang đổ vào [items] thành công. `page` = số trang vừa đổ
  /// (1-based); `list` = list thô API trả về.
  void Function(int page, List<T> list)? onPageLoaded;

  /// Chạy sau khi [replaceFirstPage] thay thế [items] bằng trang-1.
  void Function(List<T> list)? onFirstPageReplaced;

  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  int _generation = 0;
  bool _disposed = false;

  PaginatedListController({
    required this.loadPage,
    this.idOf,
    this.onPageLoaded,
    this.onFirstPageReplaced,
  });

  int get page => _page;
  bool get loading => _loading;
  bool get hasMore => _hasMore;
  String? get error => _error;

  /// Lượt tải này còn là lượt đang hiển thị không.
  bool isCurrent(int generation) => generation == _generation;

  /// Mở cuộn — gọi trong initState của màn.
  void start() => scroll.addListener(_onScroll);

  bool get disposed => _disposed;

  @override
  void notifyListeners() {
    // Request đang bay có thể quay về sau khi màn đã bị dispose — không được
    // notify lên ChangeNotifier đã dispose (ném assertion) cũng như không gọi
    // hook của màn (setState sau unmount).
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (scroll.position.pixels >= scroll.position.maxScrollExtent - 400) {
      loadMore();
    }
  }

  /// Bắt đầu lượt mới (xoá list + dedup, về trang 1, bump thế hệ). [hasMore] cho
  /// biết có còn tải tiếp không (vd search: chỉ khi đã gõ từ khoá).
  int reset({bool hasMore = true}) {
    final gen = ++_generation;
    items.clear();
    _seen.clear();
    _page = 1;
    _hasMore = hasMore;
    _error = null;
    _loading = false;
    notifyListeners();
    return gen;
  }

  /// Tải thêm một trang (cuộn tới đáy / tải tiếp). [force] bỏ qua guard loading
  /// khi màn muốn chạy ngay dù request cũ còn bay (đổi từ khoá) — request cũ bị
  /// thế hệ mới coi là hết hạn nên không ghi đè. Trả list thô vừa đổ hoặc null.
  Future<List<T>?> loadMore({bool force = false}) async {
    if ((_loading && !force) || !_hasMore) return null;
    final generation = _generation;
    final pageAtCall = _page;
    _loading = true;
    notifyListeners();
    try {
      final list = await loadPage(pageAtCall);
      if (!isCurrent(generation)) return null;
      final fresh = idOf == null
          ? list
          : list.where((x) => _seen.add(idOf!(x))).toList();
      items.addAll(fresh);
      // Hết khi: không còn phần tử mới và trang trả về không rỗng (API lặp về
      // trang đầu khi hết). Không dedup thì fresh ≡ list nên chỉ cần list rỗng.
      _hasMore = fresh.isNotEmpty && list.isNotEmpty;
      _page++;
      _error = null;
      notifyListeners();
      onPageLoaded?.call(pageAtCall, fresh);
      return list;
    } on ApiException catch (e) {
      if (isCurrent(generation)) {
        _error = e.message;
        _loading = false;
        notifyListeners();
      }
      return null;
    } finally {
      // Chỉ request mới nhất được xoá cờ loading; request cũ bị hết hạn thì để
      // nguyên (loading đã được request mới đặt lại cho chính nó).
      if (isCurrent(generation) && _loading) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Gạn sẵn items từ cache (home render cache ngay khi mở app): gán trang-1 đã
  /// "nạp" tương đương, để scroll tới thì tải trang 2. Không bump thế hệ.
  void primeFromCache(List<T> list, {bool hasMore = true}) {
    items
      ..clear()
      ..addAll(list);
    _seen
      ..clear()
      ..addAll(idOf == null ? const <Object?>[] : list.map(idOf!));
    _page = 2;
    _hasMore = hasMore;
    _error = null;
    _loading = false;
    notifyListeners();
  }

  /// Thay thế [items] bằng trang-1 (revalidate ngầm / refresh nền): giữ vị trí
  /// cuộn, không clear list đầu tiên nên không nháy khung xương. Bump thế hệ để
  /// lượt tải cũ đang bay bị bỏ.
  Future<void> replaceFirstPage({bool Function(List<T> list)? hasMore}) async {
    final generation = ++_generation;
    try {
      final list = await loadPage(1);
      if (!isCurrent(generation)) return;
      items
        ..clear()
        ..addAll(list);
      _seen
        ..clear()
        ..addAll(idOf == null ? const <Object?>[] : list.map(idOf!));
      _page = 2;
      _hasMore = hasMore?.call(list) ?? list.isNotEmpty;
      _error = null;
      _loading = false;
      notifyListeners();
      onFirstPageReplaced?.call(list);
    } on ApiException catch (e) {
      if (isCurrent(generation)) {
        _error = e.message;
        notifyListeners();
      }
    }
  }
}
