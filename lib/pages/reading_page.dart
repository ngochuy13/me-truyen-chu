import 'dart:async';

import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../services/auth.dart';
import '../services/local_readings.dart';
import '../services/aggregate/source_api_pool.dart';
import '../services/metruyen_api.dart';
import '../services/new_chapters.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../utils/route_observer.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import '../widgets/load_more_footer.dart';
import '../widgets/paginated_list_controller.dart';
import 'detail_page.dart';
import 'reading/reading_filter.dart';
import 'reading/reading_filter_bar.dart';
import 'reading/reading_row.dart';
import 'reading/reading_row_actions.dart';

/// Màn hình "Đang đọc": danh sách truyện người dùng đang theo dõi,
/// kèm tiến độ (chương đang đọc / tổng số chương). Cần đăng nhập.
class ReadingPage extends StatefulWidget {
  final MeTruyenApi api;

  /// Kho facade theo nguồn — danh sách "Đang đọc" gom mọi nguồn nên hầu hết
  /// các mục cần đọc bằng facade khác nguồn đang đăng nhập.
  final SourceApiPool pool;
  final Prefs prefs;
  final AuthController auth;

  /// Bấm vào (mở lại tab "Đang đọc") -> revalidate ngầm giữ list cũ thay vì dựng
  /// lại cả State (mất vị trí cuộn). `null` thì chỉ tải khi vào trang lần đầu.
  final Listenable? refreshTrigger;
  const ReadingPage({
    super.key,
    required this.api,
    required this.pool,
    required this.prefs,
    required this.auth,
    this.refreshTrigger,
  });

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> with RouteAware {
  /// Bộ phân trang danh sách "Đang đọc" — giữ list, cờ page/loading/hasMore/error,
  /// guard in-flight + thế hệ (bỏ kết quả request cũ khi refresh/auth đổi nguồn).
  late final PaginatedListController<Reading> _pageCtrl;

  /// Lượt soát chương mới — chạy ngầm sau khi danh sách đã hiện.
  late final NewChapterChecker _checker = NewChapterChecker(
    store: widget.prefs.localReadings,
    probe: _probeLatest,
  );

  /// Có đang mở nhóm "Đang ẩn" ra xem không.
  bool _showHidden = false;

  /// Bộ lọc tiến độ / nguồn / sắp xếp — lọc trên máy, không nạp lại.
  ReadingFilter _filter = const ReadingFilter();

  /// Khoá các mục vừa ẩn/xoá, chưa kịp nạp lại danh sách.
  ///
  /// `Dismissible` bắt buộc mục đã vuốt phải **biến khỏi cây ngay** — mà danh
  /// sách trên màn là bản chụp lúc nạp, phải đợi [_revalidate] mới thấy kho đã
  /// đổi. Tập này lấp đúng khoảng trống đó rồi tự rỗng lại.
  final Set<String> _justRemoved = {};

  static String _keyOf(Reading r) => '${r.source}:${r.bookId}';

  @override
  void initState() {
    super.initState();
    _pageCtrl =
        PaginatedListController<Reading>(
            loadPage: (page) => widget.api.fetchReadings(page: page),
            onPageLoaded: _onPageLoaded,
          )
          ..start()
          ..addListener(_onPageChanged);
    widget.auth.addListener(_onAuthChanged);
    // Luôn nạp: chưa đăng nhập thì facade trả lịch sử đọc cục bộ.
    _pageCtrl.loadMore();
    // Bấm vào tab -> revalidate ngầm giữ list + vị trí cuộn hiện có.
    widget.refreshTrigger?.addListener(_onRefreshTriggered);
    // `_pageCtrl.items` chỉ là bản chụp của `localReadings.all()` (xem
    // `MeTruyenApi.fetchReadings`). Kho bị ghi từ nhiều phía — đọc chương, đồng
    // bộ kéo về, trộn sao lưu — nên bám thẳng nguồn sự thật thay vì rải
    // `_revalidate()` ở từng chỗ gọi rồi quên mất một chỗ.
    widget.prefs.localReadings.addListener(_onReadingsChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) appRouteObserver.subscribe(this, route);
  }

  /// Route đè lên vừa đóng và tab hiện ra trở lại — trả nợ mà
  /// [_onReadingsChanged] đã hoãn trong lúc bị che.
  @override
  void didPopNext() {
    if (_pendingRevalidate) _revalidate();
  }

  /// Kho đổi trong lúc trang bị route khác che (trình đọc, chi tiết) — nợ một
  /// lượt revalidate, trả lúc quay ra.
  bool _pendingRevalidate = false;

  void _onReadingsChanged() {
    if (!mounted) return;
    // Trình đọc đè lên và ghi tiến độ mỗi lần lật chương. Nạp lại từng nhịp cho
    // một danh sách không ai nhìn thấy là phí — ghi nợ rồi trả gọn lúc back ra.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      _pendingRevalidate = true;
      return;
    }
    _revalidate();
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    widget.refreshTrigger?.removeListener(_onRefreshTriggered);
    widget.prefs.localReadings.removeListener(_onReadingsChanged);
    widget.auth.removeListener(_onAuthChanged);
    _pageCtrl.removeListener(_onPageChanged);
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  void _onRefreshTriggered() {
    if (mounted) _revalidate().then((_) => _checkNewChapters());
  }

  /// Đi hỏi các nguồn xem truyện nào ra thêm chương, rồi nạp lại danh sách để
  /// huy hiệu "N chương mới" hiện lên.
  ///
  /// Chạy ngầm và nuốt lỗi: không soát được thì màn hình vẫn y nguyên, người
  /// dùng không mất gì. Bộ soát tự siết TTL nên gọi thoải mái mỗi lần mở tab.
  Future<void> _checkNewChapters() async {
    if (!mounted || _pageCtrl.items.isEmpty) return;
    final fresh = await _checker.run();
    // Danh sách đang hiện là bản chụp lúc nạp — số chương mới nằm trong kho,
    // phải đọc lại mới thấy.
    if (fresh > 0 && mounted) await _revalidate();
  }

  /// Hỏi tổng số chương hiện tại của một truyện. Nuốt lỗi thành `0` = không
  /// biết: một site chết không được phép làm hỏng cả lượt soát.
  Future<int> _probeLatest(String sourceId, String bookId) async {
    final story = await widget.pool.of(sourceId).fetchStoryDetail(bookId);
    return story.latestIndex;
  }

  /// Revalidate ngầm: giữ nguyên danh sách đang hiển thị và vị trí cuộn, chỉ
  /// làm mới dữ liệu phía sau. Khác [_refresh] (kéo tay) — không clear list đầu
  /// tiên nên không nháy khung xương lẫn không nhảy lên đầu trang.
  Future<void> _revalidate() {
    _pendingRevalidate = false;
    return _pageCtrl.replaceFirstPage(hasMore: (list) => list.isNotEmpty);
  }

  /// Đăng nhập lẫn đăng xuất đều đổi nguồn của danh sách (máy chủ <-> cục bộ),
  /// nên nạp lại cả hai chiều.
  void _onAuthChanged() {
    if (mounted) _refresh();
  }

  /// Kéo tay / đổi nguồn: xoá list, về trang-1 rồi tải lại từ đầu.
  Future<void> _refresh() async {
    _pageCtrl.reset();
    await _pageCtrl.loadMore();
  }

  /// Nạp sẵn bìa số dòng đầu vào cache (cùng cache AppCover dùng) để cuộn tới
  /// là hiện ngay, không nháy placeholder — đồng bộ với Home/Search.
  void _onPageLoaded(int page, List<Reading> list) {
    if (!mounted) return;
    final covers = _pageCtrl.items.take(8).map((r) => r.book).toList();
    prefetchCovers(
      context,
      covers,
    );
    // Dòng Đang đọc render poster.list cỡ nhỏ — prefetch thêm biến thể đó, không
    // chỉ bản to, để cuộn tới không nháy placeholder.
    prefetchCovers(
      context,
      covers,
      width: ReadingRowMetrics.cover.toInt(),
      urlOf: (s) => s.poster.list,
    );
    if (page <= 1) _checkNewChapters();
  }

  /// Mở truyện từ danh sách "Đang đọc". Danh sách gom mọi nguồn, nên mục đến
  /// từ nguồn khác với nguồn đang chọn được mở bằng một facade riêng của đúng
  /// nguồn đó (không cần đổi nguồn trên app), rồi giải phóng sau khi đóng trang.
  Future<void> _open(BuildContext context, Reading reading) async {
    final api = widget.pool.of(reading.source);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          api: api,
          pool: widget.pool,
          prefs: widget.prefs,
          story: reading.story,
        ),
      ),
    );
    // Mở truyện ra là đã nhìn thấy chỗ mới — tắt huy hiệu ngay, không đợi đọc
    // xong chương. Huy hiệu đỏ mãi sau khi đã xem thì lần sau không ai tin nó.
    if (reading.freshChapters > 0) {
      await widget.prefs.localReadings.markSeen(reading.source, reading.bookId);
      if (mounted) await _revalidate();
    }
  }

  /// Giấu một truyện khỏi danh sách, kèm snackbar hoàn tác.
  ///
  /// Giấu chứ không xoá: tiến độ đọc còn nguyên, mở lại truyện là đọc tiếp
  /// đúng chỗ. Danh sách này gom cả trăm truyện của hàng chục nguồn — đọc thử
  /// một chương rồi bỏ là chuyện thường, không có đường dọn thì tủ "Đang đọc"
  /// biến thành bãi rác và cái chấm đỏ "có chương mới" hết ai tin.
  Future<void> _hide(Reading reading) => _removeRow(
    reading,
    apply: (store) => store.setHidden(reading.source, reading.bookId, true),
    message: 'Đã ẩn ${reading.book.name}.',
    undo: () => _restore(reading),
  );

  /// Xoá hẳn một truyện khỏi danh sách, kèm snackbar hoàn tác.
  ///
  /// Khác [_hide] ở chỗ mục biến khỏi cả nhóm "Đang ẩn": đây là lối dọn cho
  /// truyện chắc chắn không đọc nữa, không phải chỗ cất tạm.
  Future<void> _delete(Reading reading) => _removeRow(
    reading,
    apply: (store) => store.setDeleted(reading.source, reading.bookId, true),
    message: 'Đã xoá ${reading.book.name}.',
    undo: () => _undelete(reading),
  );

  /// Thân chung của ẩn/xoá: khoá dòng lại cho nó rời màn ngay, ghi kho, báo
  /// snackbar kèm lối hoàn tác, rồi nạp lại và nhả khoá.
  Future<void> _removeRow(
    Reading reading, {
    required Future<bool> Function(LocalReadingsStore store) apply,
    required String message,
    required VoidCallback undo,
  }) async {
    final key = _keyOf(reading);
    setState(() => _justRemoved.add(key));
    final ok = await apply(widget.prefs.localReadings);
    if (!mounted) return;
    if (!ok) {
      setState(() => _justRemoved.remove(key));
      return;
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(label: 'Hoàn tác', onPressed: undo),
        ),
      );
    await _revalidate();
    if (mounted) setState(() => _justRemoved.remove(key));
  }

  /// Hiện lại một truyện đã giấu.
  Future<void> _restore(Reading reading) => _putRowBack(
    reading,
    (store) => store.setHidden(reading.source, reading.bookId, false),
  );

  /// Lấy lại một truyện vừa xoá (nút "Hoàn tác" của [_delete]).
  Future<void> _undelete(Reading reading) => _putRowBack(
    reading,
    (store) => store.setDeleted(reading.source, reading.bookId, false),
  );

  Future<void> _putRowBack(
    Reading reading,
    Future<bool> Function(LocalReadingsStore store) apply,
  ) async {
    await apply(widget.prefs.localReadings);
    if (!mounted) return;
    setState(() => _justRemoved.remove(_keyOf(reading)));
    await _revalidate();
  }

  /// Nhấn giữ một dòng -> bảng chọn ẩn / hiện lại / xoá.
  Future<void> _showRowActions(Reading reading, {required bool hidden}) async {
    final action = await showReadingRowActions(
      context,
      title: reading.book.name,
      hidden: hidden,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case ReadingRowAction.hide:
        await _hide(reading);
      case ReadingRowAction.restore:
        await _restore(reading);
      case ReadingRowAction.delete:
        await _delete(reading);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đang đọc')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final store = widget.prefs.localReadings;
    final hiddenCount = store.hiddenCount;
    // Mục vừa vuốt ẩn phải rời màn ngay, đừng đợi kho nạp lại.
    final all = [
      for (final r in _pageCtrl.items)
        if (!_justRemoved.contains(_keyOf(r))) r,
    ];

    if (all.isEmpty && _pageCtrl.loading) {
      return const ReadingSkeletonList();
    }
    if (all.isEmpty && _pageCtrl.error != null) {
      return ErrorView(message: _pageCtrl.error!, onRetry: _refresh);
    }
    if (all.isEmpty && !(_showHidden && hiddenCount > 0)) {
      // Không còn chặn bằng tường đăng nhập: khách vẫn có lịch sử đọc cục bộ,
      // đăng nhập chỉ thêm phần đồng bộ giữa các máy.
      final canSync = widget.api.can.readingSync && !widget.auth.isLoggedIn;
      return EmptyView(
        icon: Icons.auto_stories_outlined,
        message: hiddenCount > 0
            ? 'Danh sách trống — $hiddenCount truyện đang ẩn.'
            : 'Bạn chưa đọc truyện nào.',
        hint: hiddenCount > 0
            ? null
            : canSync
            ? 'Đăng nhập ở tab "Tài khoản" để đồng bộ\n'
                  'lịch sử đọc giữa các thiết bị.'
            : null,
        action: hiddenCount > 0
            ? FilledButton.tonalIcon(
                onPressed: () => setState(() => _showHidden = true),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Xem truyện đã ẩn'),
              )
            : null,
      );
    }

    // Nhóm đã ẩn nối xuống cuối danh sách, chỉ khi người dùng mở ra xem.
    final rows = <(Reading, bool)>[
      for (final r in _filter.apply(all)) (r, false),
      if (_showHidden)
        for (final r in _filter.apply(store.hiddenList()))
          if (!_justRemoved.contains(_keyOf(r))) (r, true),
    ];

    return Column(
      children: [
        if (hiddenCount > 0) _buildHiddenBar(hiddenCount),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ContentWidth(
              maxWidth: 900,
              child: ListView.separated(
                controller: _pageCtrl.scroll,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                // +1 đầu: thanh lọc (cuộn theo danh sách, không ghim); +1 cuối: footer.
                itemCount: rows.length + 2,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: ReadingRowMetrics.gap),
                itemBuilder: (context, index) {
                  if (index == 0) return _buildFilterHeader(all, rows.isEmpty);
                  if (index == rows.length + 1) {
                    return LoadMoreFooter(
                      loading: _pageCtrl.loading,
                      error: _pageCtrl.error,
                      onRetry: () => _pageCtrl.loadMore(),
                    );
                  }
                  final (reading, hidden) = rows[index - 1];
                  if (hidden) return _buildHiddenTile(reading);
                  return Dismissible(
                    key: ValueKey(_keyOf(reading)),
                    // Chỉ cho vuốt một chiều: vuốt hai chiều trong danh sách
                    // dài rất dễ ẩn nhầm lúc đang cuộn ngang vô ý.
                    direction: DismissDirection.endToStart,
                    background: const HideSwipeBackground(),
                    onDismissed: (_) => _hide(reading),
                    child: StoryListTile(
                      story: reading.story,
                      cover: ReadingRowMetrics.cover,
                      padding: ReadingRowMetrics.padding,
                      alignment: CrossAxisAlignment.center,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ProgressBadge(reading: reading),
                          ReadingRowMenuButton(
                            onPressed: () =>
                                _showRowActions(reading, hidden: false),
                          ),
                        ],
                      ),
                      onTap: () => _open(context, reading),
                      onMenu: () => _showRowActions(reading, hidden: false),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Thanh lọc, kèm một dòng báo khi lọc xong không còn truyện nào — màn rỗng
  /// to đùng ở đây sẽ nuốt mất thanh lọc, người dùng hết đường bỏ lọc.
  Widget _buildFilterHeader(List<Reading> all, bool noMatch) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReadingFilterBar(
          all: all,
          filter: _filter,
          onChanged: (f) => setState(() => _filter = f),
        ),
        if (noMatch)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'Không có truyện nào khớp bộ lọc.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.palette.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Thanh "Đang ẩn N truyện" — lối vào duy nhất để lấy lại đồ đã giấu, nên nó
  /// phải nằm ngay trên danh sách chứ không nấp trong menu cài đặt.
  Widget _buildHiddenBar(int count) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
      child: Row(
        children: [
          Icon(
            Icons.visibility_off_outlined,
            size: 16,
            color: palette.textFaint,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Đang ẩn $count truyện',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _showHidden = !_showHidden),
            child: Text(_showHidden ? 'Thu lại' : 'Xem'),
          ),
        ],
      ),
    );
  }

  /// Dòng của một truyện đang ẩn: mờ đi, kèm nút hiện lại thay cho huy hiệu
  /// tiến độ — ở nhóm này thứ người dùng cần là lấy lại truyện, không phải xem
  /// còn bao nhiêu chương.
  Widget _buildHiddenTile(Reading reading) {
    return Opacity(
      opacity: 0.6,
      child: StoryListTile(
        story: reading.story,
        cover: ReadingRowMetrics.cover,
        padding: ReadingRowMetrics.padding,
        alignment: CrossAxisAlignment.center,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Hiện lại',
              icon: const Icon(Icons.visibility_outlined),
              onPressed: () => _restore(reading),
            ),
            IconButton(
              tooltip: 'Xoá khỏi danh sách',
              icon: const Icon(Icons.delete_outline_rounded),
              color: Theme.of(context).colorScheme.error,
              onPressed: () => _delete(reading),
            ),
          ],
        ),
        onTap: () => _open(context, reading),
        onMenu: () => _showRowActions(reading, hidden: true),
      ),
    );
  }
}
