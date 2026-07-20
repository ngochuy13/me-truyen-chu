import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/app_logo.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import '../widgets/story_section.dart';
import 'detail_page.dart';
import 'search_page.dart';

/// Trang chủ: hero + các mục cuộn ngang ("Mới nhất", "Đề cử") + danh sách lọc.
/// Phong cách "Grid": phẳng, bình tĩnh, hairline + shadow mềm.
class HomePage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const HomePage({super.key, required this.api, required this.prefs});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ScrollController _scroll = ScrollController();

  // Danh sách lọc chính ("Danh sách").
  final List<Story> _stories = [];
  final Set<int> _ids = {}; // chống trùng khi API lặp trang
  late StoryFilter _filter = widget.prefs.filter;
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  DateTime? _lastRefreshed;

  // Các mục curated (không phụ thuộc bộ lọc, chỉ theo giới tính).
  final List<Story> _newest = [];
  final List<Story> _recommended = [];
  bool _sectionsLoading = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadSections();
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

  /// Nạp các mục "Mới nhất" (mới cập nhật) và "Đề cử" (xem nhiều) — chạy song
  /// song, chỉ lấy trang đầu, tôn trọng giới tính đang chọn.
  Future<void> _loadSections() async {
    setState(() => _sectionsLoading = true);
    StoryFilter feed(SortOption sort) =>
        StoryFilter(sort: sort, sex: _filter.sex);
    try {
      final results = await Future.wait([
        widget.api.fetchStories(filter: feed(SortOption.newest)),
        widget.api.fetchStories(filter: feed(SortOption.mostViewed)),
      ]);
      if (!mounted) return;
      setState(() {
        _newest
          ..clear()
          ..addAll(results[0]);
        _recommended
          ..clear()
          ..addAll(results[1]);
      });
    } on ApiException {
      // Mục rỗng không nên chặn màn hình chính.
    } finally {
      if (mounted) setState(() => _sectionsLoading = false);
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

  Future<void> _refreshAll() async {
    await Future.wait([_loadSections(), _loadFirstPage()]);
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
    if (next == _filter || _sameFilter(next)) return;
    final sexChanged = next.sex != _filter.sex;
    setState(() => _filter = next);
    widget.prefs.saveFilter(next);
    if (sexChanged) _loadSections();
    _loadFirstPage();
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  bool _sameFilter(StoryFilter n) =>
      n.sort == _filter.sort &&
      n.status == _filter.status &&
      n.sex == _filter.sex &&
      n.chapters == _filter.chapters &&
      n.genre == _filter.genre;

  void _openDetail(Story story) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          DetailPage(api: widget.api, prefs: widget.prefs, story: story),
    ));
  }

  void _openSearch() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SearchPage(api: widget.api, prefs: widget.prefs),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final contentWidth =
        MediaQuery.sizeOf(context).width.clamp(0, 1200).toDouble();
    final columns = Breakpoints.storyColumns(contentWidth);
    final empty = _stories.isEmpty && _newest.isEmpty;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: ContentWidth(
          maxWidth: 1200,
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              _appBar(),
              if (empty && (_loading || _sectionsLoading))
                const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()))
              else if (empty && _error != null)
                SliverFillRemaining(
                    child: ErrorView(message: _error!, onRetry: _refreshAll))
              else ...[
                SliverToBoxAdapter(
                  child: _HeroCarousel(
                      stories: _newest.take(6).toList(), onTap: _openDetail),
                ),
                SliverToBoxAdapter(
                  child: StorySection(
                    title: 'Mới nhất',
                    stories: _newest,
                    onTap: _openDetail,
                    onSeeAll: () =>
                        _applyFilter(_filter.copyWith(sort: SortOption.newest)),
                  ),
                ),
                SliverToBoxAdapter(
                  child: StorySection(
                    title: 'Đề cử',
                    stories: _recommended,
                    onTap: _openDetail,
                    onSeeAll: () => _applyFilter(
                        _filter.copyWith(sort: SortOption.mostViewed)),
                  ),
                ),
                SliverToBoxAdapter(child: _listControls()),
                if (_stories.isEmpty)
                  SliverToBoxAdapter(child: _listEmpty())
                else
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
        IconButton(
          onPressed: _openSearch,
          icon: const Icon(Icons.search_rounded),
          tooltip: 'Tìm truyện',
        ),
        IconButton(
          onPressed: _refreshAll,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Làm mới',
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// Khối điều khiển của "Danh sách": tiêu đề + chip sắp xếp + menu lọc.
  Widget _listControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Danh sách'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final s in SortOption.values) ...[
                _SortChip(
                  label: s.label,
                  selected: _filter.sort == s,
                  onTap: () => _applyFilter(_filter.copyWith(sort: s)),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _FilterMenu<Genre>(
                icon: Icons.category_outlined,
                current: _filter.genre,
                values: kGenres,
                labelOf: (v) => v.name,
                isDefault: (v) => v.id == 0,
                onSelected: (v) => _applyFilter(_filter.copyWith(genre: v)),
              ),
              const SizedBox(width: 8),
              _FilterMenu<StatusFilter>(
                icon: Icons.flag_outlined,
                current: _filter.status,
                values: StatusFilter.values,
                labelOf: (v) => v.label,
                isDefault: (v) => v == StatusFilter.all,
                onSelected: (v) => _applyFilter(_filter.copyWith(status: v)),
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
                onSelected: (v) => _applyFilter(_filter.copyWith(chapters: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Danh sách: 1 cột -> thẻ ngang; nhiều cột -> lưới thẻ dọc (desktop).
  Widget _storySliver(List<Story> stories, int columns) {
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

  Widget _listEmpty() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadFirstPage);
    }
    return const EmptyView(message: 'Không có truyện phù hợp bộ lọc.');
  }

  Widget _footer() {
    if (_loading && _stories.isNotEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_hasMore && _stories.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text('— Đã hết —', style: Theme.of(context).textTheme.bodySmall),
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
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stories.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.stories.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final s = widget.stories[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _HeroCard(story: s, onTap: () => widget.onTap(s)),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.stories.length; i++)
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
      ],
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
    return Material(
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
              Image.network(url, fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink()),
            // Lớp phủ tối để chữ trắng luôn đọc rõ trên bìa.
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('Nổi bật',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 8),
                  Text(story.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.2)),
                  const SizedBox(height: 4),
                  Text('${story.author} · ${story.latestIndex} chương',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip sắp xếp — fill accent khi chọn, nền card yên tĩnh khi không.
class _SortChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SortChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Menu lọc bật xuống (thể loại / trạng thái / đối tượng / số chương).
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
    final fg = active ? Colors.white : scheme.onSurfaceVariant;
    return PopupMenuButton<T>(
      initialValue: current,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: active ? scheme.primary : scheme.outlineVariant),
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
