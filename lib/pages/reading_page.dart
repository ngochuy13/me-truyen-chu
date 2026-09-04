import 'dart:async';

import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/new_chapters.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../utils/route_observer.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import '../widgets/load_more_footer.dart';
import '../widgets/paginated_list_controller.dart';
import 'detail_page.dart';

/// Màn hình "Đang đọc": danh sách truyện người dùng đang theo dõi,
/// kèm tiến độ (chương đang đọc / tổng số chương). Cần đăng nhập.
class ReadingPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final AuthController auth;

  /// Bấm vào (mở lại tab "Đang đọc") -> revalidate ngầm giữ list cũ thay vì dựng
  /// lại cả State (mất vị trí cuộn). `null` thì chỉ tải khi vào trang lần đầu.
  final Listenable? refreshTrigger;
  const ReadingPage({
    super.key,
    required this.api,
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

  /// Facade mượn theo nguồn cho lượt soát, dùng lại giữa các truyện cùng nguồn
  /// và thả ra khi rời màn — dựng một facade cho mỗi truyện là dựng 20 client
  /// HTTP cho một lượt.
  final Map<String, MeTruyenApi> _probeApis = {};

  /// Có đang mở nhóm "Đang ẩn" ra xem không.
  bool _showHidden = false;

  /// Khoá các mục vừa vuốt để ẩn, chưa kịp nạp lại danh sách.
  ///
  /// `Dismissible` bắt buộc mục đã vuốt phải **biến khỏi cây ngay** — mà danh
  /// sách trên màn là bản chụp lúc nạp, phải đợi [_revalidate] mới thấy kho đã
  /// đổi. Tập này lấp đúng khoảng trống đó rồi tự rỗng lại.
  final Set<String> _justHidden = {};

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
    for (final api in _probeApis.values) {
      if (api != widget.api) api.dispose();
    }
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
    final api = _probeApis.putIfAbsent(
      sourceId,
      () => sourceId == widget.api.source.id
          ? widget.api
          : _apiForSource(sourceId),
    );
    final story = await api.fetchStoryDetail(bookId);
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
    prefetchCovers(
      context,
      _pageCtrl.items.take(8).map((r) => r.book).toList(),
    );
    if (page <= 1) _checkNewChapters();
  }

  /// Mở truyện từ danh sách "Đang đọc". Danh sách gom mọi nguồn, nên mục đến
  /// từ nguồn khác với nguồn đang chọn được mở bằng một facade riêng của đúng
  /// nguồn đó (không cần đổi nguồn trên app), rồi giải phóng sau khi đóng trang.
  Future<void> _open(BuildContext context, Reading reading) async {
    final api = reading.source == widget.api.source.id
        ? widget.api
        : _apiForSource(reading.source);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: api, prefs: widget.prefs, story: reading.book),
      ),
    );
    if (api != widget.api) api.dispose();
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
  Future<void> _hide(Reading reading) async {
    final key = _keyOf(reading);
    setState(() => _justHidden.add(key));
    final ok = await widget.prefs.localReadings.setHidden(
      reading.source,
      reading.bookId,
      true,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _justHidden.remove(key));
      return;
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã ẩn ${reading.book.name}.'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => _restore(reading),
          ),
        ),
      );
    await _revalidate();
    if (mounted) setState(() => _justHidden.remove(key));
  }

  /// Hiện lại một truyện đã giấu.
  Future<void> _restore(Reading reading) async {
    await widget.prefs.localReadings.setHidden(
      reading.source,
      reading.bookId,
      false,
    );
    if (!mounted) return;
    setState(() => _justHidden.remove(_keyOf(reading)));
    await _revalidate();
  }

  /// Facade tạm cho một nguồn cụ thể, khôi phục phiên đã lưu (nếu có) để đọc
  /// truyện lạ nguồn vẫn ghi nhận "Đang đọc" lên đúng máy chủ của nguồn đó.
  MeTruyenApi _apiForSource(String sourceId) {
    final source = SourceRegistry.byId(sourceId);
    final api = MeTruyenApi(
      source: source,
      localReadings: widget.prefs.localReadings,
    );
    final s = widget.prefs.session(source);
    if (s != null) {
      api.restoreSession(
        token: s.token,
        refreshToken: s.refreshToken,
        userId: s.userId,
      );
    }
    return api;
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
    final visible = [
      for (final r in _pageCtrl.items)
        if (!_justHidden.contains(_keyOf(r))) r,
    ];

    if (visible.isEmpty && _pageCtrl.loading) {
      return const _ReadingSkeletonList();
    }
    if (visible.isEmpty && _pageCtrl.error != null) {
      return ErrorView(message: _pageCtrl.error!, onRetry: _refresh);
    }
    if (visible.isEmpty && !(_showHidden && hiddenCount > 0)) {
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
      for (final r in visible) (r, false),
      if (_showHidden)
        for (final r in store.hiddenList()) (r, true),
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
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                itemCount: rows.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index == rows.length) {
                    return LoadMoreFooter(
                      loading: _pageCtrl.loading,
                      error: _pageCtrl.error,
                      onRetry: () => _pageCtrl.loadMore(),
                    );
                  }
                  final (reading, hidden) = rows[index];
                  if (hidden) return _buildHiddenTile(reading);
                  return Dismissible(
                    key: ValueKey(_keyOf(reading)),
                    // Chỉ cho vuốt một chiều: vuốt hai chiều trong danh sách
                    // dài rất dễ ẩn nhầm lúc đang cuộn ngang vô ý.
                    direction: DismissDirection.endToStart,
                    background: const _HideSwipeBackground(),
                    onDismissed: (_) => _hide(reading),
                    child: StoryListTile(
                      story: reading.book,
                      trailing: _ProgressBadge(reading: reading),
                      onTap: () => _open(context, reading),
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
        story: reading.book,
        trailing: IconButton(
          tooltip: 'Hiện lại',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => _restore(reading),
        ),
        onTap: () => _open(context, reading),
      ),
    );
  }
}

/// Nền đỏ hiện ra sau lưng dòng đang vuốt để ẩn.
class _HideSwipeBackground extends StatelessWidget {
  const _HideSwipeBackground();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_off_rounded,
            size: 18,
            color: theme.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 6),
          Text(
            'Ẩn',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung xương cho danh sách "Đang đọc" lúc tải lần đầu.
class _ReadingSkeletonList extends StatelessWidget {
  const _ReadingSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: const [
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
      ],
    );
  }
}

/// Huy hiệu tiến độ đọc ở bên phải mỗi dòng.
class _ProgressBadge extends StatelessWidget {
  final Reading reading;
  const _ProgressBadge({required this.reading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (reading.freshChapters > 0) ...[
          _FreshPill(count: reading.freshChapters),
          const SizedBox(height: 3),
        ],
        Text(
          'Chương ${reading.chapterIndex}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        if (reading.remaining > 0)
          Text(
            'còn ${reading.remaining} chương',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        const SizedBox(height: 3),
        Text(
          SourceRegistry.byId(reading.source).label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.outlineVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}

/// Viên "N chương mới" — thứ duy nhất trên dòng dùng màu nền đặc, vì nó là lý
/// do người dùng mở lại tab này.
class _FreshPill extends StatelessWidget {
  final int count;
  const _FreshPill({required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count chương mới',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
