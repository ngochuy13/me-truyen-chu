import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../models/reading.dart';
import '../../models/story.dart';
import '../../theme/tokens.dart';
import '../../utils/responsive.dart';
import '../../widgets/status_views.dart';
import 'chapter_tile.dart';
import 'detail_error_banner.dart';
import 'genres.dart';
import 'header_background.dart';
import 'left_header.dart';
import 'skeleton.dart';
import 'stats_row.dart';
import 'synopsis.dart';

/// Toàn bộ phần trình bày của trang chi tiết — dữ liệu + callback do
/// [DetailPage] cung cấp, giữ cho state logic gọn và tách khỏi widget.
class DetailView extends StatelessWidget {
  final ScrollController scrollController;
  final Story story;
  final List<Chapter> chapters;
  final Reading? progress;
  final bool loadingDetail;
  final String? detailError;
  final bool loadingChapters;
  final String? chapterError;
  final bool hasMoreChapters;
  final List<Widget> relatedSections;

  /// Block "Nguồn truyện": nguồn đang xem + cùng truyện ở nguồn khác.
  final Widget sourcePicker;

  /// Tên nguồn của bản đang xem, hiện thành nhãn trên header.
  final String? sourceLabel;

  final VoidCallback onRetryDetail;
  final VoidCallback onRetryChapters;
  final void Function(String chapterId) onOpenReader;
  final void Function(Chapter chapter) onOpenChapter;

  /// Bấm "Tải chương về" — do [DetailPage] cung cấp (mở sheet chọn số). `null`
  /// khi truyện chưa có chương nào.
  final VoidCallback? onDownload;

  const DetailView({
    super.key,
    required this.scrollController,
    required this.story,
    required this.chapters,
    required this.progress,
    required this.loadingDetail,
    required this.detailError,
    required this.loadingChapters,
    required this.chapterError,
    required this.hasMoreChapters,
    required this.relatedSections,
    required this.sourcePicker,
    this.sourceLabel,
    required this.onRetryDetail,
    required this.onRetryChapters,
    required this.onOpenReader,
    required this.onOpenChapter,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    // Desktop: bố cục 2 cột (thông tin trái | danh sách chương phải).
    if (MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
      return _buildWide(context);
    }
    return _buildNarrow(context);
  }

  // ----- Bố cục điện thoại: một cột cuộn dọc -----
  Widget _buildNarrow(BuildContext context) {
    return Scaffold(
      body: ContentWidth(
        maxWidth: 920,
        child: CustomScrollView(
          controller: scrollController,
          slivers: [
            _buildHeader(context),
            SliverToBoxAdapter(
              child: StatsRow(story: story, loading: loadingDetail),
            ),
            SliverToBoxAdapter(child: sourcePicker),
            if (detailError != null)
              SliverToBoxAdapter(
                child: DetailErrorBanner(
                  message: detailError!,
                  onRetry: onRetryDetail,
                ),
              ),
            if (story.genres.isNotEmpty)
              SliverToBoxAdapter(child: Genres(genres: story.genres)),
            SliverToBoxAdapter(child: Synopsis(story: story)),
            for (final section in relatedSections)
              SliverToBoxAdapter(child: section),
            SliverToBoxAdapter(child: _chapterHeader(context)),
            _buildChapterSliver(),
          ],
        ),
      ),
      bottomNavigationBar: _readBar(),
    );
  }

  // ----- Bố cục desktop: hai cột -----
  Widget _buildWide(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(story.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 400, child: _leftPane(context)),
          const VerticalDivider(width: 1),
          Expanded(child: _rightPane(context)),
        ],
      ),
    );
  }

  Widget _leftPane(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RepaintBoundary(
                  child: LeftHeader(story: story, sourceLabel: sourceLabel),
                ),
                StatsRow(story: story, loading: loadingDetail),
                sourcePicker,
                if (detailError != null)
                  DetailErrorBanner(
                    message: detailError!,
                    onRetry: onRetryDetail,
                  ),
                if (story.genres.isNotEmpty) Genres(genres: story.genres),
                Synopsis(story: story),
                ...relatedSections,
              ],
            ),
          ),
        ),
        ?_wideReadBar(context),
      ],
    );
  }

  Widget _rightPane(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _chapterHeader(context),
        Expanded(
          child: CustomScrollView(
            controller: scrollController,
            slivers: [_buildChapterSliver()],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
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
              duration: AppMotion.hover,
              child: Text(
                story.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            );
          },
        ),
        background: RepaintBoundary(
          child: HeaderBackground(story: story, sourceLabel: sourceLabel),
        ),
      ),
    );
  }

  Widget _chapterHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 12, 8),
      child: Row(
        children: [
          Text(
            'Danh sách chương',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          if (story.chapterCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${story.chapterCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const Spacer(),
          if (onDownload != null)
            TextButton.icon(
              onPressed: onDownload,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Tải chương về'),
            ),
        ],
      ),
    );
  }

  Widget _buildChapterSliver() {
    if (chapters.isEmpty && loadingChapters) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 8, 14, 24),
          child: ChapterListSkeleton(),
        ),
      );
    }
    if (chapters.isEmpty && chapterError != null) {
      return SliverToBoxAdapter(
        child: ErrorView(message: chapterError!, onRetry: onRetryChapters),
      );
    }
    if (chapters.isEmpty) {
      return const SliverToBoxAdapter(
        child: EmptyView(message: 'Chưa có chương nào.'),
      );
    }
    return SliverList.separated(
      itemCount: chapters.length + 1,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 60, endIndent: 16),
      itemBuilder: (context, index) {
        if (index == chapters.length) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: hasMoreChapters
                  ? const CircularProgressIndicator()
                  : Text(
                      '— Hết ${chapters.length} chương —',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
            ),
          );
        }
        final chapter = chapters[index];
        return ChapterTile(
          chapter: chapter,
          onTap: () => onOpenChapter(chapter),
        );
      },
    );
  }

  Widget? _readBar() {
    // Có gì đó để đọc thì dựng bar ngay (không chờ chapters về để pop-in dời
    // layout). Đang tải chapters thì hiện skeleton đúng tầm 2 nút — không nhảy
    // chiều cao khi nút đọc thật tới.
    final empty = chapters.isEmpty && !loadingChapters;
    if (empty && progress == null) return null;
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
  Widget? _wideReadBar(BuildContext context) {
    final empty = chapters.isEmpty && !loadingChapters;
    if (empty && progress == null) return null;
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
    final loading = chapters.isEmpty && loadingChapters;
    return loading ? const ReadBarSkeleton() : _readActions();
  }

  /// Nút đọc: "Đọc tiếp chương X" nếu đã đọc, kèm "Đọc từ đầu".
  Widget _readActions() {
    final first = chapters.isEmpty ? null : chapters.first;
    final p = progress;
    final canContinue = p != null && p.chapterId.isNotEmpty;
    // Chương tiếp theo từ tiến độ — có thể chưa nằm trong danh sách đã tải.
    Chapter? continueChapter;
    if (canContinue) {
      for (final c in chapters) {
        if (c.id == p.chapterId) {
          continueChapter = c;
          break;
        }
      }
    }
    final fromStart = first == null ? null : () => onOpenChapter(first);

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
              ? () => onOpenReader(p.chapterId)
              : () => onOpenChapter(continueChapter!),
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
}
