import 'package:flutter/material.dart';

import '../../models/category.dart';
import '../../models/story.dart';
import '../../services/aggregate/multi_source_feed.dart';
import '../../services/api_types.dart';
import '../../services/source/novel_source.dart';
import '../../services/source/source_capabilities.dart';
import '../../theme/tokens.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_views.dart';
import '../../widgets/story_list_tile.dart';
import 'active_filter_chip.dart';
import 'collapsing_hero.dart';
import 'home_filter_controls.dart';

/// Toàn bộ phần nhìn của trang chủ: thanh appbar + hero + bộ lọc + danh sách
/// truyện + footer. Tách khỏi `_HomePageState` để state chỉ lo dữ liệu/lấy tin,
/// còn đây chỉ dựng cây widget — giữ `home_page.dart` dưới 400 dòng.
class HomeFeedView extends StatelessWidget {
  final ScrollController scrollController;
  final int columns;
  final SourceCapabilities can;

  /// Lượt gom đang lấy truyện từ mấy nguồn, mấy nguồn hỏng.
  final FeedScope scope;
  final List<Story> stories;
  final List<Category> categories;

  /// Mọi nguồn đang bật — các lựa chọn của menu "Nguồn".
  final List<NovelSource> sources;

  /// Nguồn đang lọc riêng; `null` = gom mọi nguồn.
  final NovelSource? onlySource;
  final StoryFilter filter;
  final bool filterActive;
  final List<ActiveFilterChip> activeFilterChips;
  final bool loading;
  final String? error;
  final bool hasMore;
  final DateTime? lastRefreshed;
  final Widget hero;
  final ValueChanged<Story> onOpenDetail;
  final VoidCallback onSearch;
  final VoidCallback onRefresh;
  final VoidCallback onLoadMore;
  final VoidCallback onRetryFooter;
  final ValueChanged<StoryFilter> onApplyFilter;

  /// Chọn nguồn theo id; id rỗng = tất cả nguồn.
  final ValueChanged<String> onApplySource;
  final VoidCallback onResetFilters;

  const HomeFeedView({
    super.key,
    required this.scrollController,
    required this.columns,
    required this.can,
    required this.scope,
    required this.stories,
    required this.categories,
    required this.sources,
    required this.onlySource,
    required this.filter,
    required this.filterActive,
    required this.activeFilterChips,
    required this.loading,
    required this.error,
    required this.hasMore,
    required this.lastRefreshed,
    required this.hero,
    required this.onOpenDetail,
    required this.onSearch,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onRetryFooter,
    required this.onApplyFilter,
    required this.onApplySource,
    required this.onResetFilters,
  });

  /// Cao đúng một hero: 8 + 176 (PageView) + 8 + 6 (hàng chấm) + 2 dự phòng.
  static const double _heroHeight = 200;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        _appBar(context),
        if (stories.isEmpty && loading)
          // hasScrollBody phải để mặc định (true): HomeSkeleton là
          // ListView/GridView, tức một viewport. Đặt false thì
          // SliverFillRemaining đi đo intrinsic height của con và
          // RenderViewport ném "does not support returning intrinsic
          // dimensions" ngay frame đầu -> layout trang chủ hỏng.
          SliverFillRemaining(child: HomeSkeleton(columns: columns))
        else if (stories.isEmpty)
          SliverFillRemaining(child: _listEmpty())
        else ...[
          // Hero thu gọn khi cuộn — danh sách chiếm trọn màn hình thay vì
          // block cố định ~200px (mục "SliverAppBar hero").
          SliverPersistentHeader(
            delegate: CollapsingHeroDelegate(height: _heroHeight, child: hero),
          ),
          SliverToBoxAdapter(
            child: HomeFilterControls(
              can: can,
              scope: scope,
              sources: sources,
              onlySource: onlySource,
              categories: categories,
              filter: filter,
              filterActive: filterActive,
              activeFilterChips: activeFilterChips,
              onApplyFilter: onApplyFilter,
              onApplySource: onApplySource,
              onResetFilters: onResetFilters,
            ),
          ),
          _storySliver(stories, columns),
          SliverToBoxAdapter(child: _footer(context)),
        ],
      ],
    );
  }

  Widget _appBar(BuildContext context) {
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
                  lastRefreshed == null
                      ? 'Khám phá truyện hay mỗi ngày'
                      : 'Làm mới lúc ${clockHm(lastRefreshed!)}',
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
        if (can.search)
          IconButton(
            onPressed: onSearch,
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Tìm truyện',
          ),
        // Có nguồn chết (đã thử hết host dự phòng, hoặc quá hạn chờ) -> cảnh
        // báo ngay trên app bar, bấm để thử lại — thay vì để người dùng tự đoán
        // vì sao danh sách mỏng đi.
        if (scope.degraded)
          IconButton(
            tooltip:
                '${scope.failed}/${scope.total} nguồn đang lỗi — bấm để thử lại',
            onPressed: onRefresh,
            icon: Icon(Icons.cloud_off_rounded, color: context.palette.warn),
          ),
        IconButton(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Làm mới',
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// Danh sách: 1 cột -> thẻ ngang; nhiều cột -> lưới thẻ dọc (desktop).
  Widget _storySliver(List<Story> books, int col) {
    if (col <= 1) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: books.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => StoryListTile(
            story: books[i],
            cover: StoryListTile.coverWidthLarge,
            useHero: true,
            onTap: () => onOpenDetail(books[i]),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: col,
          childAspectRatio: 0.52,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
        ),
        itemCount: books.length,
        itemBuilder: (context, i) => StoryPosterCard(
          story: books[i],
          onTap: () => onOpenDetail(books[i]),
        ),
      ),
    );
  }

  Widget _listEmpty() {
    if (error != null) {
      return ErrorView(message: error!, onRetry: onRefresh);
    }
    // Đang lọc mà không khớp -> cho xoá lọc ngay tại chỗ. Không lọc gì mà
    // rỗng thì là feed thật sự trống (hiện thông thường, không có nút).
    if (filterActive) {
      return EmptyView(
        message: 'Không có truyện phù hợp bộ lọc.',
        action: OutlinedButton.icon(
          onPressed: onResetFilters,
          icon: const Icon(
            Icons.filter_alt_off_rounded,
            size: AppControl.iconSize,
          ),
          label: const Text('Xoá bộ lọc'),
        ),
      );
    }
    return const EmptyView(message: 'Chưa có truyện nào.');
  }

  Widget _footer(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    // Lỗi khi đang tải thêm (page 2+): có list dài đang hiển thị, đáy phải báo
    // rõ + cho thử lại ngay thay vì câm lặng (khác lỗi trang-đầu — đã có
    // ErrorView ở _listEmpty).
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Không tải thêm được. ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            TextButton(onPressed: onRetryFooter, child: const Text('Thử lại')),
          ],
        ),
      );
    }
    if (!hasMore) {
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
