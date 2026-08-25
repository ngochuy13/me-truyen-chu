import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/story.dart';
import '../services/feed_cache.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/paginated_list_controller.dart';
import 'detail_page.dart';
import 'home/active_filter_chip.dart';
import 'home/hero_carousel.dart';
import 'home/home_feed_view.dart';
import 'search_page.dart';

/// Trang chủ: hero + danh sách truyện có bộ lọc (thể loại + trạng thái).
/// Phong cách "Grid": phẳng, bình tĩnh, hairline + shadow mềm.
class HomePage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const HomePage({super.key, required this.api, required this.prefs});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Bộ phân trang feed — giữ list, cờ page/loading/hasMore/error, dedup theo
  /// id + thế hệ (bỏ kết quả request cũ khi đổi bộ lọc / tải lại trang-1).
  late final PaginatedListController<Story> _pageCtrl;
  List<Category> _categories = const [];
  late StoryFilter _filter = _supported(widget.prefs.filter);
  DateTime? _lastRefreshed;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PaginatedListController<Story>(
      loadPage: (page) => widget.api.fetchStories(filter: _filter, page: page),
      idOf: (s) => s.id,
      onPageLoaded: _onPageLoaded,
      onFirstPageReplaced: _onFirstPageReplaced,
    )
      ..start()
      ..addListener(_onPageChanged);
    _loadCategories();
    _bootstrap();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  /// Mở app là render cache cũ ngay (stale-while-revalidate) rồi mới tải nền.
  Future<void> _bootstrap() async {
    final cached = await FeedCache.instance.read(widget.api.source.id, _filter);
    if (cached != null && cached.canRender) {
      // Hiện dữ liệu cũ ngay lập tức — không skeleton, không trống màn hình.
      setState(() {
        // trang-1 đã "nạp" tương đương -> scroll tới thì tải trang 2
        _pageCtrl.primeFromCache(cached.stories);
        _categories = cached.categories;
        _lastRefreshed = cached.fetchedAt;
      });
      // Tải trước bìa hero + dòng đầu từ cache để không chờ mạng ngay frame sau.
      if (mounted) prefetchCovers(context, cached.stories);
      // Còn rất mới thì khỏi tải lại; hơi cũ (< ttl) thì tải nền, giữ cache hiển thị.
      if (!cached.shouldRefresh) return;
      await _refreshInBackground();
      return;
    }
    await _loadFirstPage();
  }

  /// Tải bản mới trang-1 trong nền, **giữ nguyên** danh sách đang hiển thị
  /// (cache cũ) — thay thế khi về (qua [PaginatedListController.replaceFirstPage]).
  /// Lỗi mạng thì cứ giữ cache cũ, chỉ báo lỗi.
  Future<void> _refreshInBackground() {
    return _pageCtrl.replaceFirstPage(hasMore: (_) => true);
  }

  /// Side-effect sau khi thay trang-1 trong nền: cập nhật mốc "làm mới", nạp
  /// sẵn bìa trang-1 vừa về và snapshot lại feed cache để lần sau render ngay.
  void _onFirstPageReplaced(List<Story> list) {
    if (!mounted) return;
    setState(() => _lastRefreshed = DateTime.now());
    prefetchCovers(context, list); // tải trước bìa trang-1 vừa về
    _writeFeedCache();
  }

  /// Snapshot trang-1 hiện tại vào cache — mở app lần sau render ngay.
  void _writeFeedCache() {
    FeedCache.instance.write(
      widget.api.source.id,
      _filter,
      _pageCtrl.items,
      _categories,
    );
  }

  @override
  void dispose() {
    _pageCtrl.removeListener(_onPageChanged);
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await widget.api.fetchCategories();
      if (mounted) setState(() => _categories = cats);
    } on ApiException {
      // Không sao — bộ lọc thể loại chỉ là tuỳ chọn.
    }
  }

  Future<void> _loadFirstPage() async {
    // Lượt mới: xoá list + dedup, về trang-1, bỏ lỗi cũ — rồi tải trang-1 ngay
    // (force để chạy dù request cũ còn bay; thế hệ mới làm request cũ hết hạn).
    _pageCtrl.reset();
    await _pageCtrl.loadMore(force: true);
  }

  /// Side-effect sau mỗi trang feed đổ vào: cập nhật mốc "làm mới", nạp sẵn bìa
  /// trang vừa về và snapshot cache khi xong trang-1 (để mở app lần sau render ngay).
  void _onPageLoaded(int page, List<Story> list) {
    if (!mounted) return;
    setState(() => _lastRefreshed = DateTime.now());
    prefetchCovers(context, list, count: 6);
    if (page == 1) _writeFeedCache();
  }

  /// Bộ lọc lưu từ nguồn trước có thể chứa kiểu sắp xếp nguồn hiện tại không
  /// làm được -> lùi về mặc định thay vì hiện một mục ma trong menu.
  StoryFilter _supported(StoryFilter f) => widget.api.can.sorts.contains(f.sort)
      ? f
      : f.copyWith(sort: SortOption.latest);

  void _applyFilter(StoryFilter next) {
    if (_sameFilter(next)) return;
    setState(() => _filter = next);
    widget.prefs.saveFilter(next);
    _loadFirstPage();
    _pageCtrl.scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  bool _sameFilter(StoryFilter n) =>
      n.status == _filter.status &&
      n.category == _filter.category &&
      n.sex == _filter.sex &&
      n.sort == _filter.sort;

  /// Có chiều lọc nào khác mặc định không — quyết định hiện chip
  /// "đang lọc theo X" + nút xoá lọc ở empty state.
  bool get _filterActive =>
      _filter.status != StatusFilter.all ||
      _filter.category.id.isNotEmpty ||
      _filter.sex != SexFilter.all ||
      _filter.sort != SortOption.latest;

  void _resetFilters() => _applyFilter(const StoryFilter());

  /// Mỗi chiều lọc đang active thành một chip xoá được — lọc nhanh liên tục
  /// thì nhìn là biết danh sách đang bị giới hạn bởi gì (và xoá từng cái).
  List<ActiveFilterChip> get _activeFilterChips => [
        if (_filter.category.id.isNotEmpty)
          ActiveFilterChip(
            label: _filter.category.name,
            onClear: () => _applyFilter(_filter.copyWith(category: kAllCategories)),
          ),
        if (_filter.status != StatusFilter.all)
          ActiveFilterChip(
            label: _filter.status.label,
            onClear: () => _applyFilter(_filter.copyWith(status: StatusFilter.all)),
          ),
        if (_filter.sex != SexFilter.all)
          ActiveFilterChip(
            label: _filter.sex.label,
            onClear: () => _applyFilter(_filter.copyWith(sex: SexFilter.all)),
          ),
        if (_filter.sort != SortOption.latest)
          ActiveFilterChip(
            label: _filter.sort.label,
            onClear: () => _applyFilter(_filter.copyWith(sort: SortOption.latest)),
          ),
      ];

  void _openDetail(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: widget.api, prefs: widget.prefs, story: story),
      ),
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchPage(api: widget.api, prefs: widget.prefs),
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
            can: widget.api.can,
            sourceHealthy: widget.api.sourceHealthy,
            stories: _pageCtrl.items,
            categories: _categories,
            filter: _filter,
            filterActive: _filterActive,
            activeFilterChips: _activeFilterChips,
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
            onResetFilters: _resetFilters,
          ),
        ),
      ),
    );
  }
}
