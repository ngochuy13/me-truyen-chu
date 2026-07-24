import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/responsive.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

/// Màn hình "Đang đọc": danh sách truyện người dùng đang theo dõi,
/// kèm tiến độ (chương đang đọc / tổng số chương). Cần đăng nhập.
class ReadingPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final AuthController auth;
  const ReadingPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.auth,
  });

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  final ScrollController _scroll = ScrollController();
  final List<Reading> _readings = [];

  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  bool _loadedForSession = false;

  /// Nguồn không đồng bộ máy chủ -> "Đang đọc" lấy từ danh sách cục bộ, không
  /// cần đăng nhập.
  bool get _local => !widget.api.can.readingSync;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.auth.addListener(_onAuthChanged);
    if (_local || widget.auth.isLoggedIn) {
      _loadedForSession = true;
      _loadMore();
    }
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuthChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    if (widget.auth.isLoggedIn && !_loadedForSession) {
      _loadedForSession = true;
      _refresh();
    } else if (!widget.auth.isLoggedIn) {
      // Đăng xuất -> xoá danh sách.
      setState(() {
        _readings.clear();
        _loadedForSession = false;
        _error = null;
      });
    }
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _readings.clear();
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
      final list = await widget.api.fetchReadings(page: _page);
      if (!mounted) return;
      setState(() {
        _readings.addAll(list);
        _hasMore = list.isNotEmpty;
        _page++;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đang đọc')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    // Nguồn đồng bộ máy chủ thì cần đăng nhập; nguồn cục bộ đọc được ngay.
    if (!_local && !widget.auth.isLoggedIn) {
      return const EmptyView(
        icon: Icons.lock_outline,
        message:
            'Đăng nhập ở tab "Tài khoản" để xem\n'
            'danh sách truyện đang đọc của bạn.',
      );
    }
    if (_readings.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_readings.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: _refresh);
    }
    if (_readings.isEmpty) {
      return const EmptyView(
        icon: Icons.auto_stories_outlined,
        message: 'Bạn chưa đọc truyện nào.',
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ContentWidth(
        maxWidth: 900,
        child: ListView.separated(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: _readings.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index == _readings.length) {
              if (_loading) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return const SizedBox(height: 24);
            }
            final reading = _readings[index];
            return StoryListTile(
              story: reading.book,
              trailing: _ProgressBadge(reading: reading),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DetailPage(
                    api: widget.api,
                    prefs: widget.prefs,
                    story: reading.book,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Huy hiệu tiến độ đọc ở bên phải mỗi dòng.
class _ProgressBadge extends StatelessWidget {
  final Reading reading;
  const _ProgressBadge({required this.reading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'Chương ${reading.chapterIndex}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        if (reading.remaining > 0)
          Text(
            'còn ${reading.remaining} chương',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
      ],
    );
  }
}
