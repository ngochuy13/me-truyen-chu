import 'dart:async';

import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/app_cover.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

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
  final ScrollController _scroll = ScrollController();
  final List<Story> _results = [];
  final Set<String> _ids = {}; // chống trùng khi API lặp trang

  Timer? _debounce;
  String _query = '';
  int _page = 1;
  bool _loading = false;
  bool _hasMore = false;
  String? _error;

  /// Từ khoá tìm gần đây (mới nhất trước) — bấm chip là tìm lại ngay.
  List<String> _history = const [];

  /// Truyện đọc nhiều khi query rỗng — gợi ý khám phá, giảm khoảng trống.
  List<Story> _hot = const [];
  bool _hotLoading = false;

  /// Đánh dấu thế hệ tìm kiếm hiện tại: đổi từ khoá mới thì bump lên để mọi
  /// request cũ của từ khoá cũ bị coi là hết hạn (bỏ kết quả + không ghi đè state).
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _history = widget.prefs.searchHistory;
    _loadHot();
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
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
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
    setState(() {
      _query = q;
      _results.clear();
      _ids.clear();
      _page = 1;
      _hasMore = q.isNotEmpty;
      _error = null;
    });
    if (q.isEmpty) return;
    // Force: chạy ngay cả khi request cũ đang bay (đang _loading) để không bỏ
    // mất từ khoá mới — request cũ bị thế hệ mới làm hết hạn, kết quả bị bỏ.
    unawaited(_loadMore(force: true));
  }

  Future<void> _loadMore({bool force = false}) async {
    // Cuộn tới đáy đang load rồi thì thôi (không duplicate request), trừ khi là
    // lần tìm với từ khoá mới (force) — lúc đó phải chạy dù request cũ còn bay.
    if (_loading && !force) return;
    if (!_hasMore || _query.isEmpty) return;
    // Bump thế hệ: mọi request cũ đang bay (từ khoá cũ) coi như hết hạn — bỏ kết
    // quả lẫn không để finally của nó ghi đè _loading của lần tìm mới.
    final generation = ++_generation;
    final pageAtCall = _page;
    setState(() => _loading = true);
    try {
      final list = await widget.api.searchStories(_query, page: pageAtCall);
      // Từ khoá đổi giữa chừng -> kết quả này thuộc lần tìm cũ, bỏ.
      if (!_current(generation)) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      final remember = pageAtCall == 1 && _query.isNotEmpty;
      setState(() {
        _results.addAll(fresh);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
        if (remember) _history = _nextHistory(_query);
      });
      // Ghi đĩa ngoài updater (side effect không chạy trong setState).
      if (remember) widget.prefs.addSearchHistory(_query);
      // Nạp sẵn bìa vài kết quả đầu vào cache để hiện ngay khi cuộn, không nháy
      // placeholder phía trên danh sách vừa trả về. Kết quả render thành ô bìa
      // nhỏ (StoryListTile dùng poster.list) nên prefetch đúng biến thể nhỏ đó,
      // khỏi tải thừa bản 720px cho một bìa bẻ.
      if (!mounted) return;
      prefetchCovers(
        context,
        fresh,
        count: 8,
        width: 66, // cỡ logic ô bìa StoryListTile — decode tự theo DPR cho khớp render
        urlOf: (s) => s.poster.list,
      );
    } on ApiException catch (e) {
      if (_current(generation)) setState(() => _error = e.message);
    } finally {
      // Chỉ request mới nhất được xoá cờ loading; request cũ bị hết hạn thì để
      // nguyên (loading đã được request mới đặt lại cho chính nó).
      if (_current(generation)) setState(() => _loading = false);
    }
  }

  /// Lịch sử mới: từ khoá hiện tại lên đầu, bỏ trùng (bỏ dấu không so — chấp
  /// nhận vì gõ trùng chỉ khác hoa/thường là hiếm). Dùng chung helper với
  /// [Prefs.addSearchHistory] để bản trong bộ nhớ khớp bản ghi trên đĩa.
  List<String> _nextHistory(String q) =>
      Prefs.mergeSearchHistory(_history, q);

  bool _current(int generation) => mounted && generation == _generation;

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
    if (_results.isEmpty && _loading) {
      return const _SearchSkeletonList();
    }
    if (_results.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: _loadMore);
    }
    if (_results.isEmpty) {
      return EmptyView(
        icon: Icons.search_off_rounded,
        message: 'Không tìm thấy truyện cho "$_query".',
      );
    }
    return ContentWidth(
      maxWidth: 900,
      child: ListView.separated(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        // Cuộn là tắt bàn phím — còn máy nhìn kết quả, không bị phím che.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: _results.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == _results.length) {
            if (_loading) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return const SizedBox(height: 24);
          }
          final story = _results[i];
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
                  _HistorySuggestionChip(
                    label: q,
                    onTap: () {
                      _controller.text = q;
                      _search(q);
                    },
                  ),
                TextButton(onPressed: _clearHistory, child: const Text('Xoá lịch sử')),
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
                itemBuilder: (context, i) => _HotStoryCard(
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

/// Pill một từ khoá trong lịch sử tìm — biểu tượng lịch sử + bấm để chạy lại
/// tìm kiếm. Riêng widget này (không tái dùng [ActiveFilterChip] ở home vốn
/// mang icon "xoá") để không gây hiểu lầm là xoá mục lịch sử.
class _HistorySuggestionChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _HistorySuggestionChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(AppControl.pillRadius);
    return Material(
      color: palette.cardBg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history_rounded, size: 13, color: palette.textFaint),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppControl.pillFontSize - 1,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ bìa nhỏ cho dải "Đọc nhiều" — cỡ cố định để dải luôn cao đều,
/// không phụ thuộc tên truyện dài ngắn.
class _HotStoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  const _HotStoryCard({required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = story.poster.cover ?? story.poster.list;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 118,
              height: 157,
              child: AppCover(url: url, fit: BoxFit.cover, placeholderIconSize: 28),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            story.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Khung xương cho kết quả tìm kiếm lúc đợi kết quả đầu tiên.
class _SearchSkeletonList extends StatelessWidget {
  const _SearchSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: const [
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
        SizedBox(height: 10),
        StoryListTileSkeleton(),
      ],
    );
  }
}
