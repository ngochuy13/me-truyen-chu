import 'dart:async';

import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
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

  /// Gõ phím -> chờ 350ms mới gọi API để khỏi spam mỗi ký tự.
  void _onChanged(String value) {
    setState(() {}); // cập nhật nút xoá ở suffix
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
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore || _query.isEmpty) return;
    setState(() => _loading = true);
    final queryAtCall = _query;
    try {
      final list = await widget.api.searchStories(_query, page: _page);
      // Kết quả của lần gõ cũ -> bỏ qua để không lẫn với từ khoá hiện tại.
      if (!mounted || queryAtCall != _query) return;
      final fresh = list.where((s) => _ids.add(s.id)).toList();
      setState(() {
        _results.addAll(fresh);
        _hasMore = fresh.isNotEmpty && list.isNotEmpty;
        _page++;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && queryAtCall == _query) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _clear,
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
