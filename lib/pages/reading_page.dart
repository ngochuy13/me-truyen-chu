import 'dart:async';

import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/new_chapters.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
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

class _ReadingPageState extends State<ReadingPage> {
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
  }

  @override
  void dispose() {
    for (final api in _probeApis.values) {
      if (api != widget.api) api.dispose();
    }
    widget.refreshTrigger?.removeListener(_onRefreshTriggered);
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
    if (_pageCtrl.items.isEmpty && _pageCtrl.loading) {
      return const _ReadingSkeletonList();
    }
    if (_pageCtrl.items.isEmpty && _pageCtrl.error != null) {
      return ErrorView(message: _pageCtrl.error!, onRetry: _refresh);
    }
    if (_pageCtrl.items.isEmpty) {
      // Không còn chặn bằng tường đăng nhập: khách vẫn có lịch sử đọc cục bộ,
      // đăng nhập chỉ thêm phần đồng bộ giữa các máy.
      final canSync = widget.api.can.readingSync && !widget.auth.isLoggedIn;
      return EmptyView(
        icon: Icons.auto_stories_outlined,
        message: canSync
            ? 'Bạn chưa đọc truyện nào.\n\n'
                  'Đăng nhập ở tab "Tài khoản" để đồng bộ\n'
                  'lịch sử đọc giữa các thiết bị.'
            : 'Bạn chưa đọc truyện nào.',
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ContentWidth(
        maxWidth: 900,
        child: ListView.separated(
          controller: _pageCtrl.scroll,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: _pageCtrl.items.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index == _pageCtrl.items.length) {
              return LoadMoreFooter(
                loading: _pageCtrl.loading,
                error: _pageCtrl.error,
                onRetry: () => _pageCtrl.loadMore(),
              );
            }
            final reading = _pageCtrl.items[index];
            return StoryListTile(
              story: reading.book,
              trailing: _ProgressBadge(reading: reading),
              onTap: () => _open(context, reading),
            );
          },
        ),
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
