import 'dart:async';

import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/load_more_footer.dart';
import '../widgets/paginated_list_controller.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';
import 'search/history_suggestion_chip.dart';
import 'search/hot_story_card.dart';
import 'search/search_skeleton_list.dart';

/// Màn hình tìm truyện theo tên (endpoint `books/search`), gõ tới đâu tìm tới
/// đó. Query rỗng thì hiện lịch sử tìm + truyện đọc nhiều để khởi động nhanh.
class SearchPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  const SearchPage({super.key, required this.api, required this.prefs});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();

  Timer? _debounce;
  String _query = '';

  /// Bộ phân trang kết quả tìm — giữ list, cờ page/loading/hasMore/error, dedup
  /// theo id + thế hệ (bỏ kết quả request cũ khi đổi từ khoá).
  late final PaginatedListController<Story> _pageCtrl;

  /// Từ khoá tìm gần đây (mới nhất trước) — bấm chip là tìm lại ngay.
  List<String> _history = const [];

  /// Truyện đọc nhiều khi query rỗng — gợi ý khám phá, giảm khoảng trống.
  List<Story> _hot = const [];
  bool _hotLoading = false;

  @override
  void initState() {
    super.initState();
    _pageCtrl =
        PaginatedListController<Story>(
            loadPage: (page) => widget.api.searchStories(_query, page: page),
            idOf: (s) => s.id,
            onPageLoaded: _onPageLoaded,
          )
          ..start()
          ..addListener(_onPageChanged);
    _history = widget.prefs.searchHistory;
    _loadHot();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  /// Tải sẵn truyện đọc nhiều (một lần khi mở màn). Nguồn nào không hỗ trợ
  /// sắp xếp "đọc nhiều" thì section tự ẩn — không gọi API vô ích. Lỗi mạng
  /// nuốt im: section gợi ý không được làm hỏng việc tìm kiếm.
  Future<void> _loadHot() async {
    if (!widget.api.can.sorts.contains(SortOption.mostRead)) return;
    setState(() => _hotLoading = true);
    try {
      final list = await widget.api.fetchStories(
        filter: const StoryFilter(sort: SortOption.mostRead),
        page: 1,
      );
      if (!mounted) return;
      setState(() {
        _hot = list.take(12).toList();
        _hotLoading = false;
      });
      prefetchCovers(context, _hot, count: 6);
    } on ApiException {
      if (mounted) setState(() => _hotLoading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pageCtrl.removeListener(_onPageChanged);
    _pageCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Gõ phím -> chờ 350ms mới gọi API để khỏi spam mỗi ký tự. Cố ý KHÔNG
  /// setState toàn body ở đây: nút xoá (suffix) tự cập nhật qua ListenableBuilder
  /// theo _controller nên không phải dựng lại danh sách kết quả cho từng phím.
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  void _search(String value) {
    final q = value.trim();
    if (q == _query) return;
    _query = q;
    // Bắt đầu lượt mới: xoá kết quả, về trang 1, chỉ tải tiếp nếu có từ khoá.
    _pageCtrl.reset(hasMore: q.isNotEmpty);
    if (q.isEmpty) return;
    // Force: chạy ngay cả khi request cũ đang bay (đang loading) để không bỏ
    // mất từ khoá mới — request cũ bị thế hệ mới làm hết hạn, kết quả bị bỏ.
    unawaited(_pageCtrl.loadMore(force: true));
  }

  /// Side-effect sau mỗi trang tìm đổ về: lưu từ khoá (trang 1) vào lịch sử +
  /// đĩa, và nạp sẵn bìa vài kết quả đầu (đúng biến thể nhỏ StoryListTile) để
  /// cuộn tới là hiện ngay, không nháy placeholder.
  void _onPageLoaded(int page, List<Story> list) {
    if (!mounted) return;
    final remember = page == 1 && _query.isNotEmpty;
    if (remember) {
      setState(() => _history = _nextHistory(_query));
      // Ghi đĩa ngoài updater (side effect không chạy trong setState).
      widget.prefs.addSearchHistory(_query);
    }
    prefetchCovers(
      context,
      list,
      count: 8,
      width:
          66, // cỡ logic ô bìa StoryListTile — decode tự theo DPR cho khớp render
      urlOf: (s) => s.poster.list,
    );
  }

  /// Lịch sử mới: từ khoá hiện tại lên đầu, bỏ trùng (bỏ dấu không so — chấp
  /// nhận vì gõ trùng chỉ khác hoa/thường là hiếm). Dùng chung helper với
  /// [Prefs.addSearchHistory] để bản trong bộ nhớ khớp bản ghi trên đĩa.
  List<String> _nextHistory(String q) => Prefs.mergeSearchHistory(_history, q);

  void _openDetail(Story story) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailPage(api: widget.api, prefs: widget.prefs, story: story),
      ),
    );
  }

  void _clear() {
    _controller.clear();
    _search('');
  }

  void _clearHistory() {
    setState(() => _history = const []);
    widget.prefs.clearSearchHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: 'Tìm truyện theo tên...',
            border: InputBorder.none,
            // Nút xoá chỉ theo text của ô nhập — tách qua ListenableBuilder để
            // gõ phím không kéo dựng lại danh sách kết quả bên dưới.
            suffixIcon: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _controller.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Xoá từ khoá',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _clear,
                    ),
            ),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_query.isEmpty) return _emptyBody();
    if (_pageCtrl.items.isEmpty && _pageCtrl.loading) {
      return const SearchSkeletonList();
    }
    if (_pageCtrl.items.isEmpty && _pageCtrl.error != null) {
      return ErrorView(
        message: _pageCtrl.error!,
        onRetry: () => _pageCtrl.loadMore(),
      );
    }
    if (_pageCtrl.items.isEmpty) {
      return EmptyView(
        icon: Icons.search_off_rounded,
        message: 'Không tìm thấy truyện cho "$_query".',
      );
    }
    return ContentWidth(
      maxWidth: 900,
      child: ListView.separated(
        controller: _pageCtrl.scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        // Cuộn là tắt bàn phím — còn máy nhìn kết quả, không bị phím che.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: _pageCtrl.items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == _pageCtrl.items.length) {
            return LoadMoreFooter(
              loading: _pageCtrl.loading,
              error: _pageCtrl.error,
              onRetry: () => _pageCtrl.loadMore(),
            );
          }
          final story = _pageCtrl.items[i];
          return StoryListTile(story: story, onTap: () => _openDetail(story));
        },
      ),
    );
  }

  /// Query rỗng: lịch sử tìm + truyện đọc nhiều. Cả hai đều trống thì về
  /// empty state thông thường như trước.
  Widget _emptyBody() {
    if (_history.isEmpty && _hot.isEmpty && !_hotLoading) {
      return const EmptyView(
        icon: Icons.search,
        message: 'Nhập tên truyện để tìm kiếm.',
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_history.isNotEmpty) ...[
            _sectionLabel('Gần đây'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in _history)
                  HistorySuggestionChip(
                    label: q,
                    onTap: () {
                      _controller.text = q;
                      _search(q);
                    },
                  ),
                TextButton(
                  onPressed: _clearHistory,
                  child: const Text('Xoá lịch sử'),
                ),
              ],
            ),
            if (_hot.isNotEmpty || _hotLoading) const SizedBox(height: 22),
          ],
          if (_hotLoading)
            const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_hot.isNotEmpty) ...[
            _sectionLabel('Đọc nhiều'),
            SizedBox(
              height: 205,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _hot.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) => HotStoryCard(
                  story: _hot[i],
                  onTap: () => _openDetail(_hot[i]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
