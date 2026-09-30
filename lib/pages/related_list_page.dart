import 'package:flutter/material.dart';

import '../models/story.dart';
import '../utils/responsive.dart';
import '../widgets/load_more_footer.dart';
import '../widgets/paginated_list_controller.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'search/search_skeleton_list.dart';

/// Danh sách **đầy đủ** truyện cùng tác giả / cùng người đăng — mở khi bấm
/// tiêu đề dải gợi ý ở trang chi tiết.
///
/// Dải ngang chỉ đủ lướt vài bìa; muốn duyệt hết kho của một người thì cần
/// danh sách dọc có phân trang như trang chủ.
class RelatedListPage extends StatelessWidget {
  /// Tên đang lọc theo ("Vô Ưu").
  final String title;

  /// Lọc theo gì, ở nguồn nào ("Người đăng · MeTruyenCV").
  final String subtitle;
  final PaginatedPageLoader<Story> load;
  final ValueChanged<Story> onTap;

  const RelatedListPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.load,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: _RelatedList(load: load, onTap: onTap),
    );
  }
}

class _RelatedList extends StatefulWidget {
  final PaginatedPageLoader<Story> load;
  final ValueChanged<Story> onTap;

  const _RelatedList({required this.load, required this.onTap});

  @override
  State<_RelatedList> createState() => _RelatedListState();
}

class _RelatedListState extends State<_RelatedList> {
  late final PaginatedListController<Story> _pageCtrl =
      PaginatedListController<Story>(loadPage: widget.load, idOf: (s) => s.id)
        ..start()
        ..addListener(_onChanged);

  @override
  void initState() {
    super.initState();
    _pageCtrl.loadMore();
  }

  @override
  void dispose() {
    _pageCtrl.removeListener(_onChanged);
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _reload() async {
    _pageCtrl.reset();
    await _pageCtrl.loadMore(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final items = _pageCtrl.items;
    if (items.isEmpty && _pageCtrl.loading) return const SearchSkeletonList();
    if (items.isEmpty && _pageCtrl.error != null) {
      return ErrorView(message: _pageCtrl.error!, onRetry: _reload);
    }
    if (items.isEmpty) return const EmptyView(message: 'Chưa có truyện nào.');
    return RefreshIndicator(
      onRefresh: _reload,
      child: ContentWidth(
        maxWidth: 900,
        child: ListView.separated(
          controller: _pageCtrl.scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: items.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            if (i == items.length) {
              return LoadMoreFooter(
                loading: _pageCtrl.loading,
                error: _pageCtrl.error,
                onRetry: () => _pageCtrl.loadMore(),
              );
            }
            return StoryListTile(
              story: items[i],
              onTap: () => widget.onTap(items[i]),
            );
          },
        ),
      ),
    );
  }
}
