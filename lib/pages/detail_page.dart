import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/reading.dart';
import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/app_cover.dart';
import '../widgets/related_stories.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_cover.dart';
import 'reader_page.dart';

/// Trang chi tiết một truyện: thông tin đầy đủ + danh sách chương.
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
  final Set<String> _chapterIds = {}; // chống trùng khi API lặp trang

  late Story _story = widget.story;
  bool _loadingDetail = true;
  String? _detailError;
  Reading? _progress; // tiến độ đọc (nếu đã đọc truyện này)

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
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final p = await widget.api.fetchBookProgress(widget.story.id);
    if (mounted && p != null && p.chapterId.isNotEmpty) {
      setState(() => _progress = p);
    }
  }

  /// Nút đọc: "Đọc tiếp chương X" nếu đã đọc, kèm "Đọc từ đầu".
  Widget _readActions() {
    final first = _chapters.isEmpty ? null : _chapters.first;
    final p = _progress;
    final canContinue = p != null && p.chapterId.isNotEmpty;
    // Chương tiếp theo từ tiến độ — có thể chưa nằm trong danh sách đã tải.
    Chapter? continueChapter;
    if (canContinue) {
      for (final c in _chapters) {
        if (c.id == p.chapterId) { continueChapter = c; break; }
      }
    }
    final fromStart = first == null ? null : () => _openChapterOrBlock(first);

    if (!canContinue) {
      return FilledButton.icon(
        onPressed: fromStart,
        icon: const Icon(Icons.auto_stories_rounded),
        label: const Text('Đọc từ đầu'),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          onPressed: continueChapter == null
              ? () => _openReader(p.chapterId)
              : () => _openChapterOrBlock(continueChapter!),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text('Đọc tiếp chương ${p.chapterIndex}'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: fromStart,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Đọc từ đầu'),
        ),
      ],
    );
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
      // Giữ lại số liệu danh sách đã có cho nguồn nào trang chi tiết mỏng hơn.
      if (mounted) {
        setState(() {
          _story = full.fillGapsFrom(_story);
          _detailError = null;
        });
      }
    } on ApiException catch (e) {
      // Chi tiết mạng lỗi thì vẫn giữ dữ liệu tóm tắt, nhưng báo để người dùng
      // biết số liệu có thể đang "cũ" thay vì giả bộ đầy đủ.
      if (mounted) setState(() => _detailError = e.message);
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  Future<void> _loadMoreChapters() async {
    if (_loadingChapters || !_hasMoreChapters) return;
    setState(() => _loadingChapters = true);
    try {
      final list = await widget.api.fetchChapters(
        widget.story.id,
        page: _chapterPage,
      );
      if (!mounted) return;
      // Chỉ giữ chương chưa có (API lặp về trang đầu khi hết chương).
      final fresh = list.where((c) => _chapterIds.add(c.id)).toList();
      final total = _story.chapterCount;
      setState(() {
        _chapters.addAll(fresh);
        _chapterPage++;
        _chapterError = null;
        // Hết khi: không còn chương mới, trang trả về rỗng,
        // hoặc đã tải đủ tổng số chương.
        _hasMoreChapters =
            fresh.isNotEmpty &&
            list.isNotEmpty &&
            (total == 0 || _chapters.length < total);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _chapterError = e.message);
    } finally {
      if (mounted) setState(() => _loadingChapters = false);
    }
  }

  /// Dải "Cùng tác giả" / "Cùng đăng bởi" — id tác giả và người đăng chỉ có
  /// sau khi tải chi tiết, nên hai dải xuất hiện muộn hơn phần đầu trang.
  List<Widget> _relatedSections() {
    final uploader = _story.uploader;
    return [
      if (_story.authorId.isNotEmpty)
        RelatedStories(
          key: ValueKey('author-${_story.authorId}'),
          title: 'Cùng tác giả',
          excludeId: _story.id,
          load: () => widget.api.fetchStoriesByAuthor(_story.authorId),
          onTap: _openStory,
        ),
      if (uploader != null)
        RelatedStories(
          key: ValueKey('uploader-${uploader.id}'),
          title: 'Cùng đăng bởi ${uploader.name}',
          excludeId: _story.id,
          load: () => widget.api.fetchStoriesByUploader(uploader.id),
          onTap: _openStory,
        ),
    ];
  }

  void _openStory(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: widget.api, prefs: widget.prefs, story: story),
      ),
    );
  }

  void _openReader(String chapterId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderPage(
          api: widget.api,
          prefs: widget.prefs,
          chapterId: chapterId,
          book: _story,
          chapters: _chapters,
        ),
      ),
    );
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  /// Mở reader nhưng chặn chương đang khoá (D1) — báo lý do thay vì vào trang
  /// trống/đòi quyền.
  void _openChapterOrBlock(Chapter chapter) {
    if (chapter.isLocked) {
      _snack('Chương này đang khoá — chưa đọc được.');
      return;
    }
    _openReader(chapter.id);
  }

  @override
  Widget build(BuildContext context) {
    // Desktop: bố cục 2 cột (thông tin trái | danh sách chương phải).
    if (MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
      return _buildWide();
    }
    return _buildNarrow();
  }

  // ----- Bố cục điện thoại: một cột cuộn dọc -----
  Widget _buildNarrow() {
    return Scaffold(
      body: ContentWidth(
        maxWidth: 920,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            _buildHeader(),
            SliverToBoxAdapter(
              child: _StatsRow(story: _story, loading: _loadingDetail),
            ),
            if (_detailError != null)
              SliverToBoxAdapter(child: _DetailErrorBanner(message: _detailError!, onRetry: _loadDetail)),
            if (_story.genres.isNotEmpty)
              SliverToBoxAdapter(child: _Genres(genres: _story.genres)),
            SliverToBoxAdapter(child: _Synopsis(story: _story)),
            for (final section in _relatedSections())
              SliverToBoxAdapter(child: section),
            SliverToBoxAdapter(child: _chapterHeader()),
            _buildChapterSliver(),
          ],
        ),
      ),
      bottomNavigationBar: _readBar(),
    );
  }

  // ----- Bố cục desktop: hai cột -----
  Widget _buildWide() {
    return Scaffold(
      appBar: AppBar(
        title: Text(_story.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 400, child: _leftPane()),
          const VerticalDivider(width: 1),
          Expanded(child: _rightPane()),
        ],
      ),
    );
  }

  Widget _leftPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RepaintBoundary(child: _LeftHeader(story: _story)),
                _StatsRow(story: _story, loading: _loadingDetail),
                if (_detailError != null)
                  _DetailErrorBanner(
                    message: _detailError!,
                    onRetry: _loadDetail,
                  ),
                if (_story.genres.isNotEmpty) _Genres(genres: _story.genres),
                _Synopsis(story: _story),
                ..._relatedSections(),
              ],
            ),
          ),
        ),
        ?_wideReadBar(),
      ],
    );
  }

  Widget _rightPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _chapterHeader(),
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [_buildChapterSliver()],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final scheme = Theme.of(context).colorScheme;
    return SliverAppBar(
      pinned: true,
      expandedHeight: 300,
      backgroundColor: scheme.primary,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.symmetric(horizontal: 56, vertical: 14),
        title: LayoutBuilder(
          builder: (context, c) {
            // Chỉ hiện tên khi đã thu gọn.
            final collapsed = c.maxHeight <= kToolbarHeight + 40;
            return AnimatedOpacity(
              opacity: collapsed ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: Text(
                _story.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            );
          },
        ),
        background: RepaintBoundary(child: _HeaderBackground(story: _story)),
      ),
    );
  }

  Widget _chapterHeader() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Text(
            'Danh sách chương',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          if (_story.chapterCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_story.chapterCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChapterSliver() {
    if (_chapters.isEmpty && _loadingChapters) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 8, 14, 24),
          child: _ChapterListSkeleton(),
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
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 60, endIndent: 16),
      itemBuilder: (context, index) {
        if (index == _chapters.length) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: _hasMoreChapters
                  ? const CircularProgressIndicator()
                  : Text(
                      '— Hết ${_chapters.length} chương —',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
            ),
          );
        }
        final chapter = _chapters[index];
        return _ChapterTile(
          chapter: chapter,
          onTap: () => _openChapterOrBlock(chapter),
        );
      },
    );
  }

  Widget? _readBar() {
    // Có gì đó để đọc thì dựng bar ngay (không chờ chapters về để pop-in dời
    // layout). Đang tải chapters thì hiện skeleton đúng tầm 2 nút — không nhảy
    // chiều cao khi nút đọc thật tới.
    final empty = _chapters.isEmpty && !_loadingChapters;
    if (empty && _progress == null) return null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: _readBarContent(),
      ),
    );
  }

  /// Bản ghim đáy cột trái cho bố cục desktop — cùng hành vi với [_readBar]
  /// ở mobile: cuộn sâu xuống danh sách chương thì "Đọc tiếp" vẫn luôn trong
  /// tầm tay, không cần cuộn ngược lên đầu trang.
  Widget? _wideReadBar() {
    final empty = _chapters.isEmpty && !_loadingChapters;
    if (empty && _progress == null) return null;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: _readBarContent(),
        ),
      ),
    );
  }

  /// Nội dung 2 nút đọc — mobile (bottom bar) và desktop (ghim đáy cột trái)
  /// dùng chung một chỗ, chỉ khác khung bọc.
  Widget _readBarContent() {
    final loading = _chapters.isEmpty && _loadingChapters;
    return loading ? const _ReadBarSkeleton() : _readActions();
  }
}

/// Nền header: bìa phóng to + làm mờ + lớp phủ gradient, cùng bìa nhỏ nổi lên.
class _HeaderBackground extends StatelessWidget {
  final Story story;
  const _HeaderBackground({required this.story});

  @override
  Widget build(BuildContext context) {
    final url = story.poster.cover;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url != null && url.isNotEmpty)
          // Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ (disk cache qua AppCover).
          AppCover(
            url: url,
            fit: BoxFit.cover,
            placeholderIconSize: 40,
          ),
        BackdropFilter(
          // Blur toàn màn hình là nguồn drop-frame chính khi cuộn header pinned
          // (BackdropFilter phải composite toàn vùng). Giảm sigma 24 -> 10 để
          // mượt trên máy yếu mà mắt thường khó thấy khác biệt — blur nhẹ cảm
          // nhận được vì phía sau là ảnh bìa cùng một sắc.
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(color: Colors.black.withValues(alpha: 0.35)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.15),
                Colors.black.withValues(alpha: 0.75),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 70, 16, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StoryCover(url: story.poster.cover, width: 108, height: 150),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      story.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.edit_outlined,
                          size: 15,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            story.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                    if (story.statusName.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          story.statusName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Header dọc cho cột trái ở bố cục desktop.
class _LeftHeader extends StatelessWidget {
  final Story story;
  const _LeftHeader({required this.story});

  @override
  Widget build(BuildContext context) {
    final url = story.poster.cover;
    // Không đặt chiều cao cố định: Stack tự co theo cột nội dung -> không tràn.
    return Stack(
      children: [
        Positioned.fill(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (url != null && url.isNotEmpty)
                // Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ (disk cache qua AppCover).
                AppCover(
                  url: url,
                  fit: BoxFit.cover,
                  placeholderIconSize: 40,
                ),
              BackdropFilter(
                // Cùng lý do với _HeaderBackground: blur 30 trên vùng header
                // desktop rộng đắt nhất page này. Hạ sigma cho cuộn/đổi chương
                // mượt, mất mát thị giác không đáng kể.
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(color: Colors.black.withValues(alpha: 0.4)),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.1),
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StoryCover(url: story.poster.cover, width: 130, height: 182),
              const SizedBox(height: 14),
              Text(
                story.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                story.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
              if (story.statusName.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    story.statusName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  final Story story;
  final bool loading;
  const _StatsRow({required this.story, required this.loading});

  @override
  Widget build(BuildContext context) {
    // Mỗi chỉ số hiện ngay nếu dữ liệu đã có sẵn (danh sách đem sang), chỉ hiện
    // vòng quay khi giá trị thực sự còn thiếu và vẫn đang tải chi tiết.
    final viewsKnown = story.viewCount > 0 || !loading;
    final scoreKnown = story.reviewScore > 0 || !loading;
    final chaptersKnown = story.chapterCount > 0 || !loading;
    final bookmarksKnown = story.bookmarkCount > 0 || !loading;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          _stat(
            context,
            compactNumber(story.viewCount),
            'Lượt xem',
            Icons.visibility_rounded,
            known: viewsKnown,
          ),
          _divider(context),
          _stat(
            context,
            story.reviewScore.toStringAsFixed(1),
            'Đánh giá',
            Icons.star_rounded,
            known: scoreKnown,
          ),
          _divider(context),
          _stat(
            context,
            '${story.chapterCount}',
            'Chương',
            Icons.menu_book_rounded,
            known: chaptersKnown,
          ),
          _divider(context),
          _stat(
            context,
            compactNumber(story.bookmarkCount),
            'Cất giữ',
            Icons.bookmark_rounded,
            known: bookmarksKnown,
          ),
        ],
      ),
    );
  }

  Widget _divider(BuildContext context) =>
      Container(width: 1, height: 34, color: Theme.of(context).dividerColor);

  Widget _stat(
    BuildContext context,
    String value,
    String label,
    IconData icon, {
    required bool known,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(height: 5),
          known
              ? Text(
                  value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                )
              : SkeletonBox(width: 34, height: 15, borderRadius: const BorderRadius.all(Radius.circular(4))),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner nhẹ báo lỗi tải chi tiết — số liệu đang hiện có thể là bản cũ từ danh
/// sách. Có nút thử lại; ẩn khi người dùng đã thấy hoặc tải lại thành công.
class _DetailErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _DetailErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: scheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppControl.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Không tải được chi tiết: $message',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Genres extends StatelessWidget {
  final List<String> genres;
  const _Genres({required this.genres});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final g in genres)
            Chip(
              label: Text(g),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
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
    final theme = Theme.of(context);
    final text = widget.story.synopsis.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Giới thiệu',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: Text(
              text,
              maxLines: _expanded ? null : 4,
              overflow: _expanded ? null : TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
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
      onTap: onTap,
      dense: true,
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '${chapter.index}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(
        chapter.name.isEmpty ? 'Chương ${chapter.index}' : chapter.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium,
      ),
      trailing: Icon(
        chapter.isLocked ? Icons.lock_outline : Icons.chevron_right,
        size: 18,
        color: theme.colorScheme.outline,
      ),
    );
  }
}

/// Khung xương cho khối danh sách chương lúc tải trang đầu.
class _ChapterListSkeleton extends StatelessWidget {
  const _ChapterListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        SkeletonBox(width: 110, height: 16),
        SizedBox(height: 14),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
        SizedBox(height: 12),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
        SizedBox(height: 12),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
        SizedBox(height: 12),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
        SizedBox(height: 12),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
      ],
    );
  }
}

/// Khung xương cho thanh đọc dưới trang chi tiết lúc chapters đang tải — giữ
/// nguyên chiều cao 2-nút để khi nút đọc thật tới thì layout không nhảy.
class _ReadBarSkeleton extends StatelessWidget {
  const _ReadBarSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
        SizedBox(height: 8),
        SkeletonBox(height: 46, borderRadius: BorderRadius.all(Radius.circular(8))),
      ],
    );
  }
}
