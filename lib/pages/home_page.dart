import 'dart:async';

import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/story.dart';
import '../services/feed_cache.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/app_cover.dart';
import '../widgets/app_logo.dart';
import '../widgets/pill_choice.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import '../widgets/story_section.dart';
import 'detail_page.dart';
import 'home/active_filter_chip.dart';
import 'home/collapsing_hero.dart';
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
  /// Cao đúng một hero: 8 + 176 (PageView) + 8 + 6 (hàng chấm) + 2 dự phòng.
  static const double _heroHeight = 200;

  final ScrollController _scroll = ScrollController();

  final List<Story> _stories = [];
  final Set<String> _ids = {}; // chống trùng khi API lặp trang
  List<Category> _categories = const [];
  late StoryFilter _filter = _supported(widget.prefs.filter);
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  DateTime? _lastRefreshed;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadCategories();
    _bootstrap();
  }

  /// Mở app là render cache cũ ngay (stale-while-revalidate) rồi mới tải nền.
  Future<void> _bootstrap() async {
    final cached = await FeedCache.instance.read(widget.api.source.id, _filter);
    if (cached != null && cached.canRender) {
      // Hiện dữ liệu cũ ngay lập tức — không skeleton, không trống màn hình.
      setState(() {
        _stories
          ..clear()
          ..addAll(cached.stories);
        _ids
          ..clear()
          ..addAll(cached.stories.map((s) => s.id));
        _categories = cached.categories;
        _page = 2; // trang-1 đã "nạp" tương đương -> scroll tới thì tải trang 2
        _hasMore = true;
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
  /// (cache cũ) — thay thế khi về. Lỗi mạng thì cứ giữ cache cũ, chỉ báo lỗi.
  Future<void> _refreshInBackground() async {
    try {
      final list = await widget.api.fetchStories(filter: _filter, page: 1);
      if (!mounted) return;
      setState(() {
        _stories
          ..clear()
          ..addAll(list);
        _ids
          ..clear()
          ..addAll(list.map((s) => s.id));
        _page = 2;
        _hasMore = true;
        _lastRefreshed = DateTime.now();
      });
      prefetchCovers(context, list); // tải trước bìa trang-1 vừa về
      _writeFeedCache();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Snapshot trang-1 hiện tại vào cache — mở app lần sau render ngay.
  void _writeFeedCache() {
    FeedCache.instance.write(
      widget.api.source.id,
      _filter,
      _stories,
      _categories,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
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

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 500) {
      _loadMore();
    }
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _stories.clear();
      _ids.clear();
      _page = 1;
      _hasMore = true;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final list = await widget.api.fetchStories(filter: _filter, page: _page);
      if (!mounted) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      // Gộp append + nới lỏng cờ loading vào MỘT setState (giữa chúng không còn
      // await) — trước đây là hai lần rebuild cả CustomScrollView cho mỗi trang.
      setState(() {
        _stories.addAll(fresh);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
        _lastRefreshed = DateTime.now();
        _loading = false;
      });
      // Prefetch bìa trang mới đổ vào (người dùng đang cuộn tới đó).
      prefetchCovers(context, fresh, count: 6);
      // Chỉ snapshot trang-1 — đủ để mở app render ngay bản lần sau.
      if (_page == 2) _writeFeedCache();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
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
    _scroll.animateTo(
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
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              _appBar(),
              if (_stories.isEmpty && _loading)
                // hasScrollBody phải để mặc định (true): HomeSkeleton là
                // ListView/GridView, tức một viewport. Đặt false thì
                // SliverFillRemaining đi đo intrinsic height của con và
                // RenderViewport ném "does not support returning intrinsic
                // dimensions" ngay frame đầu -> layout trang chủ hỏng.
                SliverFillRemaining(
                  child: HomeSkeleton(columns: columns),
                )
              else if (_stories.isEmpty)
                SliverFillRemaining(child: _listEmpty())
              else ...[
                // Hero thu gọn khi cuộn — danh sách chiếm trọn màn hình
                // thay vì block cố định ~200px (mục "SliverAppBar hero").
                SliverPersistentHeader(
                  delegate: CollapsingHeroDelegate(
                    height: _heroHeight,
                    child: _HeroCarousel(
                      stories: _stories.take(6).toList(),
                      onTap: _openDetail,
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _listControls()),
                _storySliver(_stories, columns),
                SliverToBoxAdapter(child: _footer()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _appBar() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SliverAppBar(
      floating: true,
      titleSpacing: 16,
      toolbarHeight: 68,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      title: Row(
        children: [
          const AppLogo(size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Mê Truyện Chữ', style: theme.textTheme.titleMedium),
                Text(
                  _lastRefreshed == null
                      ? 'Khám phá truyện hay mỗi ngày'
                      : 'Làm mới lúc ${clockHm(_lastRefreshed!)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (widget.api.can.search)
          IconButton(
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Tìm truyện',
          ),
        // Nguồn chết (đã thử hết host dự phòng) -> cảnh báo ngay trên app
        // bar, bấm để thử lại — thay vì để người dùng tự đoán.
        ValueListenableBuilder<bool>(
          valueListenable: widget.api.sourceHealthy,
          builder: (context, healthy, _) {
            if (healthy) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Nguồn này có vẻ đang lỗi — bấm để thử lại',
              onPressed: _loadFirstPage,
              icon: Icon(Icons.cloud_off_rounded, color: context.palette.warn),
            );
          },
        ),
        IconButton(
          onPressed: _loadFirstPage,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Làm mới',
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// Khối điều khiển lọc — chỉ hiện những thứ nguồn hiện tại làm được.
  Widget _listControls() {
    final can = widget.api.can;
    final menus = <Widget>[
      if (can.sorts.length > 1)
        _FilterMenu<SortOption>(
          icon: Icons.swap_vert_rounded,
          current: _filter.sort,
          values: can.sorts,
          labelOf: (v) => v.label,
          isDefault: (v) => v == SortOption.latest,
          onSelected: (v) => _applyFilter(_filter.copyWith(sort: v)),
        ),
      if (can.categoryFilter)
        _FilterMenu<Category>(
          icon: Icons.category_outlined,
          current: _filter.category,
          values: [kAllCategories, ..._categories],
          labelOf: (v) => v.name,
          isDefault: (v) => v.id.isEmpty,
          onSelected: (v) => _applyFilter(_filter.copyWith(category: v)),
        ),
      if (can.genderFilter)
        _FilterMenu<SexFilter>(
          icon: Icons.wc_outlined,
          current: _filter.sex,
          values: SexFilter.values,
          labelOf: (v) => v.label,
          isDefault: (v) => v == SexFilter.all,
          onSelected: (v) => _applyFilter(_filter.copyWith(sex: v)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tiêu đề chạy theo kiểu sắp xếp -> nhìn là biết danh sách đang là gì.
        SectionHeader(title: _filter.sort.label),
        if (can.statusFilter) ...[
          PillBar(
            children: [
              for (final s in StatusFilter.values)
                PillChoice(
                  label: s.label,
                  selected: _filter.status == s,
                  onTap: () => _applyFilter(_filter.copyWith(status: s)),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (menus.isNotEmpty) PillBar(children: menus),
        if (_filterActive) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ..._activeFilterChips,
              ActiveFilterChip(label: 'Xoá tất cả', onClear: _resetFilters),
            ],
          ),
        ],
        SizedBox(height: can.hasAnyFilter ? 12 : 4),
      ],
    );
  }

  /// Danh sách: 1 cột -> thẻ ngang; nhiều cột -> lưới thẻ dọc (desktop).
  Widget _storySliver(List<Story> stories, int columns) {
    if (columns <= 1) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: stories.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => StoryListTile(
            story: stories[i],
            onTap: () => _openDetail(stories[i]),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          childAspectRatio: 0.52,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
        ),
        itemCount: stories.length,
        itemBuilder: (context, i) => StoryPosterCard(
          story: stories[i],
          onTap: () => _openDetail(stories[i]),
        ),
      ),
    );
  }

  Widget _listEmpty() {
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadFirstPage);
    }
    // Đang lọc mà không khớp -> cho xoá lọc ngay tại chỗ. Không lọc gì mà
    // rỗng thì là feed thật sự trống (hiện thông thường, không có nút).
    if (_filterActive) {
      return EmptyView(
        message: 'Không có truyện phù hợp bộ lọc.',
        action: OutlinedButton.icon(
          onPressed: _resetFilters,
          icon: const Icon(Icons.filter_alt_off_rounded,
              size: AppControl.iconSize),
          label: const Text('Xoá bộ lọc'),
        ),
      );
    }
    return const EmptyView(message: 'Chưa có truyện nào.');
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    // Lỗi khi đang tải thêm (page 2+): có list dài đang hiển thị, đáy phải báo
    // rõ + cho thử lại ngay thay vì câm lặng (khác lỗi trang-đầu — đã có
    // ErrorView ở _listEmpty).
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Không tải thêm được. ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            TextButton(
              onPressed: () {
                setState(() => _error = null);
                _loadMore();
              },
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }
    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            '— Đã hết —',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}

/// Hero: carousel bìa lớn có lớp phủ tối + tên truyện.
class _HeroCarousel extends StatefulWidget {
  final List<Story> stories;
  final ValueChanged<Story> onTap;
  const _HeroCarousel({required this.stories, required this.onTap});

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  final _controller = PageController(viewportFraction: 0.92);

  /// Để PageView điều khiển dot active ở widget con [_HeroDots] mà không phải
  /// setState lại cả subtree PageView (nơi đang dựng 6 _HeroCard nặng) mỗi lần
  /// vuốt — chỉ mình hàng dot được rebuild.
  final _dotsKey = GlobalKey<_HeroDotsState>();

  Timer? _autoTimer;

  /// Tự chuyển trang cho carousel ("banner quay") để hero đỡ tĩnh và lộ nhiều
  /// truyện hơn. Tạm dừng khi người dùng rê/tuýt để không tranh với tay họ — chỉ
  /// quay trở lại ở lần vuốt kế tiếp qua onPageChanged.
  bool _paused = false;

  /// Chỉ tự chuyển khi có trên 1 trang; một bìa thì quay làm gì.
  bool get _canAuto => widget.stories.length > 1;

  void _restartTimer() {
    _autoTimer?.cancel();
    if (!_canAuto) return;
    _autoTimer = Timer(const Duration(seconds: 5), _autoAdvance);
  }

  Future<void> _autoAdvance() async {
    if (!mounted || _paused || !_canAuto) return;
    final next = (_controller.page?.round() ?? 0) + 1;
    await _controller.animateToPage(
      next % widget.stories.length,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  /// Người dùng bắt tay vào: tạm dừng auto (họ đang tự lật). Vuốt xong
  /// (onPageChanged) sẽ nối lại chu kỳ.
  void _handleInteraction(ScrollStartNotification n) {
    if (n.dragDetails == null) return; // chỉ khi do người dùng kéo/rê
    _paused = true;
    _autoTimer?.cancel();
  }

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stories.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          // NotificationListener bắt lúc người dùng bắt đầu rê/nhấc tay để tạm
          // dừng auto; ScrollUpdateCollection không thể thiếu cho chu kỳ liền mạch.
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification) _handleInteraction(n);
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.stories.length,
              // Mỗi lần dừng hẳn ở một trang -> nối lại chu kỳ 5s (cũng chạy khi
              // auto vừa lật xong, nên quay liên tục cho tới khi người dùng chạm).
              onPageChanged: (i) {
                _paused = false;
                _restartTimer();
                _dotsKey.currentState?._setIndex(i);
              },
              itemBuilder: (context, i) {
                final s = widget.stories[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _HeroCard(story: s, onTap: () => widget.onTap(s)),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        _HeroDots(key: _dotsKey, count: widget.stories.length),
      ],
    );
  }
}

/// Hàng chấm trạng thái của hero — giữ riêng state active (đúng index) để vuốt
/// carousel chỉ rebuild hàng chấm, không kéo theo PageView đang dựng card nặng.
class _HeroDots extends StatefulWidget {
  final int count;
  const _HeroDots({super.key, required this.count});

  @override
  State<_HeroDots> createState() => _HeroDotsState();
}

class _HeroDotsState extends State<_HeroDots> {
  int _index = 0;

  void _setIndex(int i) {
    if (i != _index) setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      // Hàng chấm chỉ là trang trí — không để TalkBack đọc từng chấm.
      child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < widget.count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == _index ? scheme.primary : scheme.outlineVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  const _HeroCard({required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = story.poster.cover ?? story.poster.list;
    return Semantics(
      // Gộp toàn thẻ thành một mục bấm được loại "mở truyện <tên>". Không để
      // TalkBack đọc rời rạc từng dòng chữ/gradient trên ảnh.
      button: true,
      label: 'Mở truyện ${story.name}',
      hint: 'Xem chi tiết và đọc',
      excludeSemantics: true,
      child: Material(
      color: scheme.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null && url.isNotEmpty)
              AppCover(
                url: url,
                fit: BoxFit.cover,
                placeholderIconSize: 40,
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xE6000000), Color(0x33000000)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    // Dùng onPrimary thay hardcode trắng: primary có thể sáng
                    // trong dark theme -> chữ trắng tụt tương phản.
                    child: Text(
                      'Nổi bật',
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    story.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${story.author} · ${story.latestIndex} chương',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Chip trạng thái — fill accent khi chọn, nền card yên tĩnh khi không.
/// Menu lọc bật xuống (thể loại). Danh sách dài -> popup tự cuộn.
class _FilterMenu<T> extends StatelessWidget {
  final IconData icon;
  final T current;
  final List<T> values;
  final String Function(T) labelOf;
  final bool Function(T)? isDefault;
  final ValueChanged<T> onSelected;

  const _FilterMenu({
    required this.icon,
    required this.current,
    required this.values,
    required this.labelOf,
    required this.onSelected,
    this.isDefault,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final active = isDefault == null ? true : !isDefault!(current);
    return PopupMenuButton<T>(
      initialValue: current,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(maxHeight: 420, minWidth: 220),
      itemBuilder: (context) => [
        for (final v in values)
          PopupMenuItem<T>(
            value: v,
            child: Row(
              children: [
                Icon(
                  v == current
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: v == current
                      ? palette.accentOnSurface
                      : palette.textFaint,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(labelOf(v))),
              ],
            ),
          ),
      ],
      // Cùng PillChoice với chip trạng thái -> cả thanh lọc chung một chiều cao.
      child: PillChoice(
        label: labelOf(current),
        selected: active,
        icon: icon,
        showChevron: true,
      ),
    );
  }
}
