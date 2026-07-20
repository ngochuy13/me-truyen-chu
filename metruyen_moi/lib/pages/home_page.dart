import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/app_logo.dart';
import '../widgets/glass.dart';
import '../widgets/status_views.dart';
import '../widgets/story_cover.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';
import 'search_page.dart';

/// Trang chủ: hero carousel + danh mục nhanh + danh sách truyện có bộ lọc.
class HomePage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const HomePage({super.key, required this.api, required this.prefs});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ScrollController _scroll = ScrollController();
  final List<Story> _stories = [];
  final Set<int> _ids = {}; // chống trùng khi API lặp trang

  late StoryFilter _filter = widget.prefs.filter;
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  DateTime? _lastRefreshed; // lần cuối lấy dữ liệu thành công từ máy chủ

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadFirstPage();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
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

  /// Lọc số chương phía client (API không hỗ trợ).
  bool _passesChapters(Story s) {
    final min = _filter.chapters.min;
    if (min == 0) return true;
    final count = s.chapterCount > 0 ? s.chapterCount : s.latestIndex;
    return count >= min;
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final list = await widget.api.fetchStories(filter: _filter, page: _page);
      if (!mounted) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      final matched = fresh.where(_passesChapters).toList();
      setState(() {
        _stories.addAll(matched);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
        _lastRefreshed = DateTime.now();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    // Bộ lọc số chương có thể loại nhiều truyện -> nạp tiếp cho đủ hiển thị.
    if (mounted && _hasMore && !_loading && _stories.length < 12) {
      _loadMore();
    }
  }

  void _applyFilter(StoryFilter next) {
    if (next.sort == _filter.sort &&
        next.status == _filter.status &&
        next.sex == _filter.sex &&
        next.chapters == _filter.chapters &&
        next.genre == _filter.genre) {
      return;
    }
    setState(() => _filter = next);
    widget.prefs.saveFilter(next);
    _loadFirstPage();
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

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
    final featured = _stories.take(5).toList();
    final rest = _stories.length > 5 ? _stories.sublist(5) : const <Story>[];
    // Số cột tính theo bề rộng nội dung thực (đã giới hạn 1200px).
    final contentWidth =
        MediaQuery.sizeOf(context).width.clamp(0, 1200).toDouble();
    final columns = Breakpoints.storyColumns(contentWidth);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(
              child: LiquidBackground(blobs: AppTheme.blobColors)),
          RefreshIndicator(
            onRefresh: _loadFirstPage,
            child: ContentWidth(
              maxWidth: 1200,
              child: CustomScrollView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  _appBar(),
                  if (_stories.isEmpty)
                    SliverFillRemaining(child: _emptyState())
                  else ...[
                    SliverToBoxAdapter(
                      child: _FeaturedCarousel(
                          stories: featured, onTap: _openDetail),
                    ),
                    SliverToBoxAdapter(
                      child: _CategoryRow(
                        current: _filter.sort,
                        onSelected: (s) =>
                            _applyFilter(_filter.copyWith(sort: s)),
                      ),
                    ),
                    SliverToBoxAdapter(child: _sectionHeader()),
                    _storySliver(rest, columns),
                    SliverToBoxAdapter(child: _footer()),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Danh sách: 1 cột -> thẻ ngang; nhiều cột -> lưới thẻ dọc (desktop).
  Widget _storySliver(List<Story> stories, int columns) {
    // Sort "Mới đăng" -> thẻ hiển thị ngày đăng thay vì ngày ra chương cuối.
    final byPublished = _filter.sort == SortOption.newlyPosted;
    if (columns <= 1) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: stories.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => StoryListTile(
            story: stories[i],
            preferPublished: byPublished,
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
          preferPublished: byPublished,
          onTap: () => _openDetail(stories[i]),
        ),
      ),
    );
  }

  Widget _appBar() {
    final theme = Theme.of(context);
    return SliverAppBar(
      floating: true,
      titleSpacing: 16,
      toolbarHeight: 72,
      backgroundColor: theme.colorScheme.surface.withValues(alpha: 0.72),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      // Thanh kính mờ: làm mờ nội dung cuộn phía sau để chữ luôn đọc rõ.
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: const SizedBox.expand(),
        ),
      ),
      title: Row(
        children: [
          const AppLogo(size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Mê Truyện Chữ',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                Row(
                  children: [
                    if (_lastRefreshed != null) ...[
                      Icon(Icons.cloud_done_rounded,
                          size: 13, color: theme.colorScheme.primary),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                          _lastRefreshed == null
                              ? 'Khám phá truyện hay mỗi ngày'
                              : 'Làm mới lúc ${clockHm(_lastRefreshed!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.outline)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed: _openSearch,
          icon: const Icon(Icons.search_rounded),
          tooltip: 'Tìm truyện',
        ),
        Container(
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
          ),
          child: IconButton(
            onPressed: _loadFirstPage,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Row(
        children: [
          Text('Danh sách',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          // Bộ lọc dồn về bên phải; cuộn ngang khi hẹp, neo mép phải.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                children: [
                  _FilterMenu<Genre>(
                    icon: Icons.category_outlined,
                    current: _filter.genre,
                    values: kGenres,
                    labelOf: (v) => v.name,
                    isDefault: (v) => v.id == 0,
                    onSelected: (v) =>
                        _applyFilter(_filter.copyWith(genre: v)),
                  ),
                  const SizedBox(width: 8),
                  _FilterMenu<StatusFilter>(
                    icon: Icons.flag_outlined,
                    current: _filter.status,
                    values: StatusFilter.values,
                    labelOf: (v) => v.label,
                    isDefault: (v) => v == StatusFilter.all,
                    onSelected: (v) =>
                        _applyFilter(_filter.copyWith(status: v)),
                  ),
                  const SizedBox(width: 8),
                  _FilterMenu<SexFilter>(
                    icon: Icons.people_outline,
                    current: _filter.sex,
                    values: SexFilter.values,
                    labelOf: (v) => v.label,
                    isDefault: (v) => v == SexFilter.all,
                    onSelected: (v) => _applyFilter(_filter.copyWith(sex: v)),
                  ),
                  const SizedBox(width: 8),
                  _FilterMenu<ChapterFilter>(
                    icon: Icons.menu_book_outlined,
                    current: _filter.chapters,
                    values: ChapterFilter.values,
                    labelOf: (v) => v.label,
                    isDefault: (v) => v == ChapterFilter.all,
                    onSelected: (v) =>
                        _applyFilter(_filter.copyWith(chapters: v)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadFirstPage);
    }
    return const EmptyView(message: 'Không có truyện phù hợp bộ lọc.');
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text('— Đã hết —',
              style: Theme.of(context).textTheme.bodySmall),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}

/// Hero carousel: các truyện nổi bật dạng thẻ gradient trượt ngang.
class _FeaturedCarousel extends StatefulWidget {
  final List<Story> stories;
  final ValueChanged<Story> onTap;
  const _FeaturedCarousel({required this.stories, required this.onTap});

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  final _controller = PageController(viewportFraction: 0.9);
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.stories.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final s = widget.stories[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: _FeaturedCard(story: s, onTap: () => widget.onTap(s)),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.stories.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _index
                      ? scheme.primary
                      : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  const _FeaturedCard({required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      elevation: 8,
      shadowColor: AppTheme.brandColors.first.withValues(alpha: 0.5),
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppTheme.brandGradient),
          child: Stack(
            children: [
              // Ánh sáng kính chéo góc trên.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.28),
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.10),
                      ],
                      stops: const [0, 0.5, 1],
                    ),
                  ),
                ),
              ),
              Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StoryCover(url: story.poster.cover, width: 90, height: 128),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('Nổi bật',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(height: 10),
                      Text(story.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.2)),
                      const SizedBox(height: 6),
                      Text(story.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70)),
                      const Spacer(),
                      Row(
                        children: [
                          const Icon(Icons.menu_book_rounded,
                              size: 15, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text('${story.latestIndex} chương',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                          const SizedBox(width: 14),
                          const Icon(Icons.arrow_forward_rounded,
                              size: 15, color: Colors.white),
                          const SizedBox(width: 4),
                          const Text('Đọc',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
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

/// Hàng danh mục nhanh (theo tiêu chí sắp xếp) dạng icon tròn.
class _CategoryRow extends StatelessWidget {
  final SortOption current;
  final ValueChanged<SortOption> onSelected;
  const _CategoryRow({required this.current, required this.onSelected});

  static const _icons = {
    SortOption.newest: Icons.update_rounded,
    SortOption.newlyPosted: Icons.fiber_new_rounded,
    SortOption.mostViewed: Icons.local_fire_department_rounded,
    SortOption.topRated: Icons.star_rounded,
    SortOption.mostDiscussed: Icons.forum_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        // clipBehavior: none để glow/bóng của ô được chọn không bị cắt cụt.
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        children: [
          for (final s in SortOption.values)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: GestureDetector(
                onTap: () => onSelected(s),
                child: Column(
                  children: [
                    s == current
                        ? Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              gradient: AppTheme.brandGradient,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.brandColors[1]
                                      .withValues(alpha: 0.4),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Icon(_icons[s], color: Colors.white),
                          )
                        : GlassContainer(
                            radius: 18,
                            opacity: 0.55,
                            child: SizedBox(
                              width: 54,
                              height: 54,
                              child: Icon(_icons[s],
                                  color: scheme.onSurfaceVariant),
                            ),
                          ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 62,
                      child: Text(s.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: s == current
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: s == current
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Chip lọc dạng menu bật xuống (trạng thái / đối tượng).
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
    final scheme = Theme.of(context).colorScheme;
    final active = isDefault == null ? true : !isDefault!(current);
    final fg = active ? scheme.onPrimary : scheme.onSurfaceVariant;
    return PopupMenuButton<T>(
      initialValue: current,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                  color: v == current ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 10),
                Text(labelOf(v)),
              ],
            ),
          ),
      ],
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(labelOf(current),
                style: TextStyle(
                    color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
            Icon(Icons.expand_more, size: 18, color: fg),
          ],
        ),
      ),
    );
  }
}
