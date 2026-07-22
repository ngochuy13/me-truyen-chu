import 'package:flutter/material.dart';

import '../models/category.dart';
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
  final ScrollController _scroll = ScrollController();

  final List<Story> _stories = [];
  final Set<String> _ids = {}; // chống trùng khi API lặp trang
  List<Category> _categories = const [];
  late StoryFilter _filter = widget.prefs.filter;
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
    _loadFirstPage();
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
      setState(() {
        _stories.addAll(fresh);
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
  }

  void _applyFilter(StoryFilter next) {
    if (_sameFilter(next)) return;
    setState(() => _filter = next);
    widget.prefs.saveFilter(next);
    _loadFirstPage();
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  bool _sameFilter(StoryFilter n) =>
      n.status == _filter.status &&
      n.category == _filter.category &&
      n.sex == _filter.sex;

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

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadFirstPage,
        child: ContentWidth(
          maxWidth: 1200,
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              _appBar(),
              if (_stories.isEmpty && _loading)
                const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()))
              else if (_stories.isEmpty)
                SliverFillRemaining(child: _listEmpty())
              else ...[
                SliverToBoxAdapter(
                  child: _HeroCarousel(
                      stories: _stories.take(6).toList(), onTap: _openDetail),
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
        const SectionHeader(title: 'Danh sách'),
        if (can.statusFilter) ...[
          _ControlRow(children: [
            for (final s in StatusFilter.values)
              _SortChip(
                label: s.label,
                selected: _filter.status == s,
                onTap: () => _applyFilter(_filter.copyWith(status: s)),
              ),
          ]),
          const SizedBox(height: 10),
        ],
        if (menus.isNotEmpty) _ControlRow(children: menus),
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

/// Chip trạng thái — fill accent khi chọn, nền card yên tĩnh khi không.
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

/// Menu lọc bật xuống (thể loại). Danh sách dài -> popup tự cuộn.
/// Hàng điều khiển cuộn ngang, tự chèn khoảng cách giữa các mục.
class _ControlRow extends StatelessWidget {
  final List<Widget> children;
  const _ControlRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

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
                  color: v == current ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(labelOf(v))),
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
