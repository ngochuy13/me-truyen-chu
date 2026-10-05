import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/story.dart';
import '../services/aggregate/aggregated_stories.dart';
import '../services/aggregate/multi_source_feed.dart';
import '../services/aggregate/source_api_pool.dart';
import '../services/feed_cache.dart';
import '../theme/tokens.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/paginated_list_controller.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';
import 'home/active_filter_chip.dart';
import 'home/home_feed_view.dart';
import 'home/home_filter.dart';
import 'home/hero_carousel.dart';
import 'search_page.dart';

/// Trang chủ: hero + danh sách truyện gom từ **mọi nguồn đang bật**, có bộ lọc.
///
/// Nguồn đang chọn ở tab "Nguồn" chỉ còn quyết định *đăng nhập bằng tài khoản
/// nào*; danh sách ở đây không phụ thuộc nó nữa (xem [AggregatedStories]).
class HomePage extends StatefulWidget {
  final MeTruyenApi api;
  final SourceApiPool pool;
  final Prefs prefs;
  const HomePage({
    super.key,
    required this.api,
    required this.pool,
    required this.prefs,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Bộ phân trang feed — giữ list, cờ page/loading/hasMore/error, dedup theo
  /// id + thế hệ (bỏ kết quả request cũ khi đổi bộ lọc / tải lại trang-1).
  late final PaginatedListController<Story> _pageCtrl;

  /// Các nguồn tham gia lượt gom. Không phải `final`: `RootShell` giữ trang chủ
  /// sống trong `IndexedStack`, nên bật/tắt nguồn ở tab "Nguồn" **không** dựng
  /// lại màn này — phải tự nghe [Prefs.activeSourcesRevision] mà dựng lại lượt
  /// gom (xem [_onSourcesChanged]).
  late List<NovelSource> _sources = widget.prefs.activeSources;

  /// Nguồn người dùng lọc riêng; `null` = gom mọi nguồn đang bật.
  late NovelSource? _onlySource = _findActive(widget.prefs.homeSourceId);

  late AggregatedStories _aggregated = _buildAggregated();

  /// Khả năng gộp của cả nhóm nguồn — điều khiển lọc hiện khi *có nguồn nào đó*
  /// làm được, nguồn không hiểu sẽ tự bị loại khỏi lượt gom.
  late SourceCapabilities _can = _unionOfSources();

  late StoryFilter _filter = widget.prefs.filter.supportedBy(_can);
  late MultiSourceFeed _feed = _aggregated.listing(_filter);

  /// Nguồn đang bật có id [id]. `null` khi id rỗng hoặc nguồn đã bị tắt — lọc
  /// theo một nguồn đã tắt là ra trang chủ trống trơn không lý do.
  NovelSource? _findActive(String? id) =>
      _sources.where((s) => s.id == id).firstOrNull;

  /// Các nguồn thật sự tham gia lượt gom.
  List<NovelSource> get _feedSources =>
      _onlySource == null ? _sources : [_onlySource!];

  AggregatedStories _buildAggregated() => AggregatedStories(
    pool: widget.pool,
    sources: _feedSources,
    // Nguồn đang đăng nhập làm bản đại diện khi một truyện có ở nhiều nguồn —
    // mở ra là nguồn ghi được tiến độ đọc lên máy chủ.
    preferred: widget.api.source,
  );

  SourceCapabilities _unionOfSources() =>
      SourceCapabilities.union([for (final s in _feedSources) s.capabilities]);

  /// Dựng lại lượt gom sau khi tập nguồn tham gia đổi. Gọi trong `setState`.
  void _rescope() {
    _can = _unionOfSources();
    // Bộ lọc đang chọn có thể chỉ nguồn vừa rời lượt gom mới làm được.
    _filter = _filter.supportedBy(_can);
    _aggregated = _buildAggregated();
    _feed = _aggregated.listing(_filter);
  }

  List<Category> _categories = const [];
  DateTime? _lastRefreshed;

  @override
  void initState() {
    super.initState();
    _pageCtrl =
        PaginatedListController<Story>(
            loadPage: _loadBatch,
            // Cùng một bookId ở hai nguồn là hai truyện khác nhau -> khoá phải
            // kèm nguồn, không thì nguồn thứ hai bị dedup nuốt sạch.
            idOf: (s) => '${s.sourceId}:${s.id}',
            onPageLoaded: _onPageLoaded,
            onFirstPageReplaced: _onFirstPageReplaced,
          )
          ..start()
          ..addListener(_onPageChanged);
    widget.prefs.activeSourcesRevision.addListener(_onSourcesChanged);
    _loadCategories();
    _bootstrap();
  }

  /// Người dùng vừa bật/tắt một nguồn (hoặc một vòng đồng bộ nền vừa làm việc
  /// đó): dựng lại lượt gom trên tập nguồn mới rồi tải từ đầu.
  void _onSourcesChanged() {
    if (!mounted) return;
    final only = _onlySource;
    setState(() {
      _sources = widget.prefs.activeSources;
      // Tắt đúng nguồn đang lọc -> quay về gom mọi nguồn.
      _onlySource = _findActive(only?.id);
      _rescope();
    });
    if (_onlySource != only) _loadCategories();
    _loadFirstPage();
  }

  /// Một lượt truyện kế tiếp. `page == 1` là tín hiệu "bắt đầu lại" của
  /// [PaginatedListController] (kéo làm mới / đổi bộ lọc) — bộ gom giữ con trỏ
  /// trang riêng cho từng nguồn nên chỉ cần bảo nó reset.
  Future<List<Story>> _loadBatch(int page) {
    if (page == 1) _feed.reset();
    return _feed.nextBatch();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  /// Mở app là render cache cũ ngay (stale-while-revalidate) rồi mới tải nền.
  Future<void> _bootstrap() async {
    final cached = await FeedCache.instance.read(_cacheKey, _filter);
    if (cached != null && cached.canRender) {
      // Hiện dữ liệu cũ ngay lập tức — không skeleton, không trống màn hình.
      setState(() {
        // trang-1 đã "nạp" tương đương -> scroll tới thì tải lượt kế
        _pageCtrl.primeFromCache(cached.stories);
        _categories = cached.categories;
        _lastRefreshed = cached.fetchedAt;
      });
      // Bộ gom chưa hề phát những truyện này (chúng đến từ cache đĩa) — báo cho
      // nó biết, không thì cuộn xuống là gặp lại đúng danh sách đang hiện.
      _feed.skip(cached.stories);
      // Tải trước bìa hero + dòng đầu từ cache để không chờ mạng ngay frame sau.
      _prefetchCovers(cached.stories);
      // Còn rất mới thì khỏi tải lại; hơi cũ (< ttl) thì tải nền, giữ cache hiển thị.
      if (!cached.shouldRefresh) return;
      await _pageCtrl.replaceFirstPage(hasMore: (_) => true);
      return;
    }
    await _loadFirstPage();
  }

  /// Khoá cache phụ thuộc tập nguồn đang bật — tắt một nguồn là trang chủ khác
  /// hẳn, không được lấy lại bản chụp của tập nguồn cũ.
  String get _cacheKey =>
      FeedCache.scopeKey([for (final s in _feedSources) s.id]);

  /// Side-effect sau khi thay trang-1 trong nền: cập nhật mốc "làm mới", nạp
  /// sẵn bìa vừa về và snapshot lại feed cache để lần sau render ngay.
  void _onFirstPageReplaced(List<Story> list) {
    if (!mounted) return;
    setState(() => _lastRefreshed = DateTime.now());
    _prefetchCovers(list);
    _writeFeedCache();
  }

  /// Snapshot lượt đầu hiện tại vào cache — mở app lần sau render ngay.
  void _writeFeedCache() {
    FeedCache.instance.write(_cacheKey, _filter, _pageCtrl.items, _categories);
  }

  /// Nạp sẵn bìa trang chủ đúng biến thể từng surface: hero/grid cần bản to
  /// (`cover ?? list`), danh sách dọc render `poster.list` cỡ nhỏ — ghép đúng
  /// cache key thì cuộn tới mới hit, không nháy placeholder.
  void _prefetchCovers(List<Story> stories, {int count = 10}) {
    if (!mounted) return;
    prefetchCovers(context, stories, count: count);
    final contentWidth = MediaQuery.sizeOf(
      context,
    ).width.clamp(0, 1200).toDouble();
    if (Breakpoints.storyColumns(contentWidth) <= 1) {
      prefetchCovers(
        context,
        stories,
        count: count,
        width: StoryListTile.coverWidthLarge.toInt(),
        urlOf: (s) => s.poster.list,
      );
    }
  }

  @override
  void dispose() {
    widget.prefs.activeSourcesRevision.removeListener(_onSourcesChanged);
    _pageCtrl.removeListener(_onPageChanged);
    _pageCtrl.dispose();
    super.dispose();
  }

  /// Danh sách thể loại lấy từ nguồn **đang đăng nhập** — mỗi nguồn một bộ thể
  /// loại riêng, phải chọn một bộ để hiện trong menu. `SourceFilterResolver`
  /// dịch lựa chọn đó sang thể loại tương ứng của từng nguồn khác theo tên.
  ///
  /// Đang lọc một nguồn thì lấy đúng bộ thể loại của nguồn đó: menu mà liệt kê
  /// thể loại nguồn ấy không có thì chọn vào là ra danh sách rỗng.
  Future<void> _loadCategories() async {
    final only = _onlySource;
    final api = only == null ? widget.api : widget.pool.forSource(only);
    try {
      final cats = await api.fetchCategories();
      // Người dùng đã đổi nguồn trong lúc chờ -> bộ thể loại này hết đúng.
      if (!mounted || only != _onlySource) return;
      setState(() => _categories = cats);
    } on ApiException {
      // Không sao — bộ lọc thể loại chỉ là tuỳ chọn.
    }
  }

  Future<void> _loadFirstPage() async {
    // Lượt mới: xoá list + dedup, bỏ lỗi cũ — rồi tải ngay (force để chạy dù
    // request cũ còn bay; thế hệ mới làm request cũ hết hạn).
    _pageCtrl.reset();
    await _pageCtrl.loadMore(force: true);
  }

  /// Side-effect sau mỗi lượt truyện đổ vào: cập nhật mốc "làm mới", nạp sẵn
  /// bìa vừa về và snapshot cache khi xong lượt đầu.
  void _onPageLoaded(int page, List<Story> list) {
    if (!mounted) return;
    setState(() => _lastRefreshed = DateTime.now());
    _prefetchCovers(list, count: 6);
    if (page == 1) _writeFeedCache();
  }

  /// Lối vào chung của mọi thao tác lọc: đổi nguồn và/hoặc bộ lọc trong **một**
  /// lượt tải — "Xoá tất cả" đổi cả hai mà tải hai lần là nháy danh sách.
  void _applyScope(NovelSource? source, StoryFilter next) {
    final sourceChanged = source != _onlySource;
    if (!sourceChanged && next.sameAs(_filter)) return;
    setState(() {
      _onlySource = source;
      _filter = next;
      // Bộ lọc mới = lượt gom mới: con trỏ trang của từng nguồn, đệm và bộ nhớ
      // "đã phát truyện nào" đều thuộc về bộ lọc cũ.
      _rescope();
    });
    widget.prefs.saveFilter(_filter);
    if (sourceChanged) {
      widget.prefs.saveHomeSourceId(source?.id ?? '');
      _loadCategories();
    }
    _loadFirstPage();
    _pageCtrl.scroll.animateTo(
      0,
      duration: AppMotion.page,
      curve: AppMotion.enter,
    );
  }

  void _applyFilter(StoryFilter next) => _applyScope(_onlySource, next);

  void _applySource(String id) => _applyScope(_findActive(id), _filter);

  void _resetFilters() => _applyScope(null, const StoryFilter());

  /// Chip "đang lọc theo X" — nguồn đứng đầu vì nó giới hạn mạnh nhất.
  List<ActiveFilterChip> get _activeChips => [
    if (_onlySource != null)
      ActiveFilterChip(
        label: _onlySource!.label,
        onClear: () => _applySource(''),
      ),
    ...activeFilterChips(_filter, _applyFilter),
  ];

  /// Mở truyện bằng facade của **đúng nguồn** nó đến từ, không phải nguồn đang
  /// đăng nhập.
  void _openDetail(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          api: widget.pool.of(story.sourceId),
          pool: widget.pool,
          prefs: widget.prefs,
          story: story,
        ),
      ),
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchPage(pool: widget.pool, prefs: widget.prefs),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contentWidth = MediaQuery.sizeOf(
      context,
    ).width.clamp(0, 1200).toDouble();
    final columns = Breakpoints.storyColumns(contentWidth);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadFirstPage,
        child: ContentWidth(
          maxWidth: 1200,
          child: HomeFeedView(
            scrollController: _pageCtrl.scroll,
            columns: columns,
            can: _can,
            scope: _feed.scope,
            stories: _pageCtrl.items,
            categories: _categories,
            filter: _filter,
            sources: _sources,
            onlySource: _onlySource,
            filterActive: _filter.isActive || _onlySource != null,
            activeFilterChips: _activeChips,
            loading: _pageCtrl.loading,
            error: _pageCtrl.error,
            hasMore: _pageCtrl.hasMore,
            lastRefreshed: _lastRefreshed,
            hero: HeroCarousel(
              stories: _pageCtrl.items.take(6).toList(),
              onTap: _openDetail,
            ),
            onOpenDetail: _openDetail,
            onSearch: _openSearch,
            onRefresh: _loadFirstPage,
            onLoadMore: () => _pageCtrl.loadMore(),
            onRetryFooter: () => _pageCtrl.loadMore(),
            onApplyFilter: _applyFilter,
            onApplySource: _applySource,
            onResetFilters: _resetFilters,
          ),
        ),
      ),
    );
  }
}
