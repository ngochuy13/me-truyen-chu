import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/formatters.dart';
import '../widgets/status_views.dart';
import '../widgets/story_cover.dart';
import 'reader_page.dart';

/// Trang chi tiết một truyện: thông tin đầy đủ + danh sách chương.
///
/// Nhận sẵn [story] từ danh sách để hiển thị ngay, đồng thời gọi API
/// lấy bản đầy đủ (số chương, lượt xem, đánh giá...) ở nền.
class DetailPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final Story story;

  const DetailPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.story,
  });

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final ScrollController _scroll = ScrollController();
  final List<Chapter> _chapters = [];

  late Story _story = widget.story;
  bool _loadingDetail = true;

  int _chapterPage = 1;
  bool _loadingChapters = false;
  bool _hasMoreChapters = true;
  String? _chapterError;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadDetail();
    _loadMoreChapters();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMoreChapters();
    }
  }

  Future<void> _loadDetail() async {
    try {
      final full = await widget.api.fetchStoryDetail(widget.story.id);
      if (mounted) setState(() => _story = full);
    } on ApiException {
      // Giữ nguyên dữ liệu tóm tắt đã có; không chặn người dùng.
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  Future<void> _loadMoreChapters() async {
    if (_loadingChapters || !_hasMoreChapters) return;
    setState(() => _loadingChapters = true);
    try {
      final list =
          await widget.api.fetchChapters(widget.story.id, page: _chapterPage);
      if (!mounted) return;
      setState(() {
        _chapters.addAll(list);
        _hasMoreChapters = list.isNotEmpty;
        _chapterPage++;
        _chapterError = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _chapterError = e.message);
    } finally {
      if (mounted) setState(() => _loadingChapters = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 20,
            title: Text(_story.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          SliverToBoxAdapter(
            child: _Header(story: _story, loading: _loadingDetail),
          ),
          SliverToBoxAdapter(child: _Synopsis(story: _story)),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Danh sách chương',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          _buildChapterSliver(),
        ],
      ),
    );
  }

  Widget _buildChapterSliver() {
    if (_chapters.isEmpty && _loadingChapters) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_chapters.isEmpty && _chapterError != null) {
      return SliverToBoxAdapter(
        child: ErrorView(message: _chapterError!, onRetry: _loadMoreChapters),
      );
    }
    if (_chapters.isEmpty) {
      return const SliverToBoxAdapter(
        child: EmptyView(message: 'Chưa có chương nào.'),
      );
    }
    return SliverList.separated(
      itemCount: _chapters.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
      itemBuilder: (context, index) {
        if (index == _chapters.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: _hasMoreChapters
                  ? const CircularProgressIndicator()
                  : const Text('— Hết danh sách chương —'),
            ),
          );
        }
        final chapter = _chapters[index];
        return _ChapterTile(
          chapter: chapter,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ReaderPage(
                api: widget.api,
                prefs: widget.prefs,
                chapterId: chapter.id,
                storyName: _story.name,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final Story story;
  final bool loading;
  const _Header({required this.story, required this.loading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoryCover(url: story.poster.cover, width: 110, height: 150),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(story.name, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text('Tác giả: ${story.author}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: theme.colorScheme.outline)),
                    const SizedBox(height: 8),
                    if (story.statusName.isNotEmpty)
                      Chip(
                        label: Text(story.statusName),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _StatsRow(story: story, loading: loading),
          if (story.genres.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in story.genres)
                  Chip(
                    label: Text(g),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final Story story;
  final bool loading;
  const _StatsRow({required this.story, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _stat(context, Icons.menu_book_outlined, '${story.chapterCount}',
              'Chương', loading),
          _stat(context, Icons.remove_red_eye_outlined,
              compactNumber(story.viewCount), 'Lượt xem', loading),
          _stat(context, Icons.star_outline,
              story.reviewScore.toStringAsFixed(1), 'Đánh giá', loading),
          _stat(context, Icons.bookmark_outline,
              compactNumber(story.bookmarkCount), 'Cất giữ', loading),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String value, String label,
      bool loading) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(height: 4),
          loading
              ? const SizedBox(
                  height: 14,
                  width: 14,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(value,
                  style:
                      const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 2),
          Text(label,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}

class _Synopsis extends StatefulWidget {
  final Story story;
  const _Synopsis({required this.story});

  @override
  State<_Synopsis> createState() => _SynopsisState();
}

class _SynopsisState extends State<_Synopsis> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.story.synopsis.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Giới thiệu',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 6),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: Text(
              text,
              maxLines: _expanded ? null : 4,
              overflow: _expanded ? null : TextOverflow.ellipsis,
              style: const TextStyle(height: 1.5),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Thu gọn' : 'Xem thêm'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  final Chapter chapter;
  final VoidCallback onTap;
  const _ChapterTile({required this.chapter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Text('${chapter.index}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      ),
      title: Text(
        chapter.name.isEmpty ? 'Chương ${chapter.index}' : chapter.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text('${compactNumber(chapter.wordCount)} chữ'),
      trailing: chapter.isLocked
          ? Icon(Icons.lock_outline, size: 18, color: theme.colorScheme.outline)
          : null,
    );
  }
}
