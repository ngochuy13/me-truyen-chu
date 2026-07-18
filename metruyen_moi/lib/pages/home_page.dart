import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

/// Màn hình danh sách truyện với bộ lọc và cuộn vô hạn.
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

  late StoryFilter _filter = widget.prefs.filter;
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;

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
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _stories.clear();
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
      final list =
          await widget.api.fetchStories(filter: _filter, page: _page);
      if (!mounted) return;
      setState(() {
        _stories.addAll(list);
        _hasMore = list.isNotEmpty;
        _page++;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilter(StoryFilter next) {
    if (next.sort == _filter.sort &&
        next.status == _filter.status &&
        next.sex == _filter.sex) {
      return;
    }
    setState(() => _filter = next);
    widget.prefs.saveFilter(next);
    _loadFirstPage();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Truyện mới'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _FilterBar(filter: _filter, onChanged: _applyFilter),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_stories.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_stories.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: _loadFirstPage);
    }
    if (_stories.isEmpty) {
      return const EmptyView(message: 'Không có truyện phù hợp bộ lọc.');
    }
    return RefreshIndicator(
      onRefresh: _loadFirstPage,
      child: ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: _stories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == _stories.length) return _footer();
          final story = _stories[index];
          return StoryListTile(
            story: story,
            onTap: () => _openDetail(story),
          );
        },
      ),
    );
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_hasMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('— Hết —')),
      );
    }
    return const SizedBox(height: 24);
  }

  void _openDetail(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: widget.api, prefs: widget.prefs, story: story),
      ),
    );
  }
}

/// Thanh lọc gồm 3 nhóm: sắp xếp, trạng thái, đối tượng.
class _FilterBar extends StatelessWidget {
  final StoryFilter filter;
  final ValueChanged<StoryFilter> onChanged;

  const _FilterBar({required this.filter, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          _FilterMenu<SortOption>(
            icon: Icons.sort,
            current: filter.sort,
            values: SortOption.values,
            labelOf: (v) => v.label,
            onSelected: (v) => onChanged(filter.copyWith(sort: v)),
          ),
          const SizedBox(width: 8),
          _FilterMenu<StatusFilter>(
            icon: Icons.flag_outlined,
            current: filter.status,
            values: StatusFilter.values,
            labelOf: (v) => v.label,
            isDefault: (v) => v == StatusFilter.all,
            onSelected: (v) => onChanged(filter.copyWith(status: v)),
          ),
          const SizedBox(width: 8),
          _FilterMenu<SexFilter>(
            icon: Icons.people_outline,
            current: filter.sex,
            values: SexFilter.values,
            labelOf: (v) => v.label,
            isDefault: (v) => v == SexFilter.all,
            onSelected: (v) => onChanged(filter.copyWith(sex: v)),
          ),
        ],
      ),
    );
  }
}

/// Một chip lọc dạng menu bật xuống.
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
