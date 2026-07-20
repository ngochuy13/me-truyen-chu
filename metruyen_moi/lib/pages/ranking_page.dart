import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/responsive.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

/// Bảng xếp hạng truyện theo tháng (endpoint `books/ranking`).
/// Cho chọn đối tượng (nam/nữ) và tiêu chí (xem/đề cử/bình luận/quà tặng).
class RankingPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const RankingPage({super.key, required this.api, required this.prefs});

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  final ScrollController _scroll = ScrollController();
  final List<Story> _stories = [];
  final Set<int> _ids = {}; // chống trùng khi API lặp trang

  int _gender = 1; // 1 = truyện nam, 2 = truyện nữ
  RankingType _type = RankingType.view;
  late final DateTime _now = DateTime.now();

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
      final list = await widget.api.fetchRanking(
        gender: _gender,
        type: _type,
        month: _now.month,
        year: _now.year,
        page: _page,
      );
      if (!mounted) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      setState(() {
        _stories.addAll(fresh);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setGender(int gender) {
    if (gender == _gender) return;
    setState(() => _gender = gender);
    _loadFirstPage();
  }

  void _setType(RankingType type) {
    if (type == _type) return;
    setState(() => _type = type);
    _loadFirstPage();
  }

  void _openDetail(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: widget.api, prefs: widget.prefs, story: story),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Xếp hạng tháng ${_now.month}/${_now.year}')),
      body: Column(
        children: [
          _controls(),
          const Divider(height: 1),
          Expanded(child: _list()),
        ],
      ),
    );
  }

  Widget _controls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                  value: 1, label: Text('Truyện nam'), icon: Icon(Icons.male)),
              ButtonSegment(
                  value: 2,
                  label: Text('Truyện nữ'),
                  icon: Icon(Icons.female)),
            ],
            selected: {_gender},
            onSelectionChanged: (s) => _setGender(s.first),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in RankingType.values) ...[
                  ChoiceChip(
                    label: Text(t.label),
                    selected: t == _type,
                    onSelected: (_) => _setType(t),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    if (_stories.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_stories.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: _loadFirstPage);
    }
    if (_stories.isEmpty) {
      return const EmptyView(
        icon: Icons.leaderboard_outlined,
        message: 'Chưa có dữ liệu xếp hạng.',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadFirstPage,
      child: ContentWidth(
        maxWidth: 900,
        child: ListView.separated(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: _stories.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            if (i == _stories.length) {
              if (_loading) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return const SizedBox(height: 24);
            }
            return _RankedTile(
              rank: i + 1,
              story: _stories[i],
              onTap: () => _openDetail(_stories[i]),
            );
          },
        ),
      ),
    );
  }
}

/// Thẻ truyện có huy hiệu thứ hạng gắn ở góc bìa.
class _RankedTile extends StatelessWidget {
  final int rank;
  final Story story;
  final VoidCallback onTap;
  const _RankedTile({
    required this.rank,
    required this.story,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        StoryListTile(story: story, onTap: onTap),
        // IgnorePointer: chạm vào huy hiệu vẫn mở được thẻ bên dưới.
        Positioned(
          top: 16,
          left: 16,
          child: IgnorePointer(child: _RankBadge(rank: rank)),
        ),
      ],
    );
  }
}

/// Huy hiệu số thứ hạng — top 3 tô màu vàng/bạc/đồng.
class _RankBadge extends StatelessWidget {
  final int rank;
  const _RankBadge({required this.rank});

  static final _podium = [
    Colors.amber.shade600,
    Colors.blueGrey.shade400,
    Colors.brown.shade400,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top3 = rank <= 3;
    final bg = top3 ? _podium[rank - 1] : theme.colorScheme.surface;
    final fg = top3 ? Colors.white : theme.colorScheme.onSurfaceVariant;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        '$rank',
        style: theme.textTheme.labelMedium
            ?.copyWith(color: fg, fontWeight: FontWeight.w800),
      ),
    );
  }
}
