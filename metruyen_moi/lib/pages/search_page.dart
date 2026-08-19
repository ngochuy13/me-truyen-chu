import 'dart:async';

import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

/// Màn hình tìm truyện theo tên (endpoint `books/search`), gõ tới đâu tìm tới đó.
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

  /// Đánh dấu thế hệ tìm kiếm hiện tại: đổi từ khoá mới thì bump lên để mọi
  /// request cũ của từ khoá cũ bị coi là hết hạn (bỏ kết quả + không ghi đè state).
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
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

  Future<void> _search(String value) async {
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
    await _loadMore(force: true);
  }

  Future<void> _loadMore({bool force = false}) async {
    // Cuộn tới đáy đang load rồi thì thôi (không duplicate request), trừ khi là
    // lần tìm với từ khoá mới (force) — lúc đó phải chạy dù request cũ còn bay.
    if (_loading && !force) return;
    if (!_hasMore || _query.isEmpty) return;
    // Bump thế hệ: mọi request cũ đang bay (từ khoá cũ) coi như hết hạn — bỏ kết
    // quả lẫn không để finally của nó ghi đè _loading của lần tìm mới.
    final generation = ++_generation;
    setState(() => _loading = true);
    final pageAtCall = _page;
    try {
      final list = await widget.api.searchStories(_query, page: pageAtCall);
      // Từ khoá đổi giữa chừng -> kết quả này thuộc lần tìm cũ, bỏ.
      if (!_current(generation)) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      setState(() {
        _results.addAll(fresh);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
      });
      // Nạp sẵn bìa vài kết quả đầu vào cache để hiện ngay khi cuộn, không nháy
      // placeholder phía trên danh sách vừa trả về. Kết quả render thành ô bìa
      // nhỏ (StoryListTile dùng poster.list) nên prefetch đúng biến thể nhỏ đó,
      // khỏi tải thừa bản 720px cho một bìa bẻ.
      prefetchCovers(
        fresh,
        count: 8,
        width: 198,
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
    if (_query.isEmpty) {
      return const EmptyView(
        icon: Icons.search,
        message: 'Nhập tên truyện để tìm kiếm.',
      );
    }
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
