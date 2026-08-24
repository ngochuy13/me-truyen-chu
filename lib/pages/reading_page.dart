import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import '../widgets/story_list_tile.dart';
import 'detail_page.dart';

/// Màn hình "Đang đọc": danh sách truyện người dùng đang theo dõi,
/// kèm tiến độ (chương đang đọc / tổng số chương). Cần đăng nhập.
class ReadingPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final AuthController auth;

  /// Bấm vào (mở lại tab "Đang đọc") -> revalidate ngầm giữ list cũ thay vì dựng
  /// lại cả State (mất vị trí cuộn). `null` thì chỉ tải khi vào trang lần đầu.
  final Listenable? refreshTrigger;
  const ReadingPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.auth,
    this.refreshTrigger,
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

  /// Đếm số lượt nạp lại. Kết quả của lượt cũ về muộn thì bị bỏ, khỏi đổ lịch
  /// sử của phiên trước vào danh sách vừa xoá.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.auth.addListener(_onAuthChanged);
    // Luôn nạp: chưa đăng nhập thì facade trả lịch sử đọc cục bộ.
    _loadMore();
    // Bấm vào tab -> revalidate ngầm giữ list + vị trí cuộn hiện có.
    widget.refreshTrigger?.addListener(_onRefreshTriggered);
  }

  @override
  void dispose() {
    widget.refreshTrigger?.removeListener(_onRefreshTriggered);
    widget.auth.removeListener(_onAuthChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onRefreshTriggered() {
    if (mounted) _revalidate();
  }

  /// Revalidate ngầm: giữ nguyên danh sách đang hiển thị và vị trí cuộn, chỉ
  /// làm mới dữ liệu phía sau. Khác [_refresh] (kéo tay) — không clear list đầu
  /// tiên nên không nháy khung xương lẫn không nhảy lên đầu trang.
  Future<void> _revalidate() async {
    final generation = ++_generation;
    try {
      final list = await widget.api.fetchReadings(page: 1);
      if (!_current(generation)) return;
      setState(() {
        _readings
          ..clear()
          ..addAll(list);
        _page = 2;
        _hasMore = list.isNotEmpty;
        _error = null;
        _loading = false; // nhả nếu lượt load đang chạy (đã bị generation này thay thế)
      });
    } on ApiException catch (e) {
      if (_current(generation)) setState(() => _error = e.message);
    }
  }

  /// Đăng nhập lẫn đăng xuất đều đổi nguồn của danh sách (máy chủ <-> cục bộ),
  /// nên nạp lại cả hai chiều.
  void _onAuthChanged() {
    if (mounted) _refresh();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _refresh() async {
    _generation++;
    setState(() {
      _readings.clear();
      _page = 1;
      _hasMore = true;
      _error = null;
      _loading = false; // nhả chỗ cho lượt mới; lượt cũ tự bỏ kết quả
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final generation = _generation;
    setState(() => _loading = true);
    try {
      final list = await widget.api.fetchReadings(page: _page);
      if (!_current(generation)) return;
      setState(() {
        _readings.addAll(list);
        _hasMore = list.isNotEmpty;
        _page++;
        _error = null;
      });
    } on ApiException catch (e) {
      if (_current(generation)) setState(() => _error = e.message);
    } finally {
      if (_current(generation)) setState(() => _loading = false);
    }
    // Nạp sẵn bìa số dòng đầu vào cache (cùng cache AppCover dùng) để cuộn tới
    // là hiện ngay, không nháy placeholder — đồng bộ với Home/Search.
    if (mounted && _current(generation)) {
      prefetchCovers(context, _readings.take(8).map((r) => r.book).toList());
    }
  }

  /// Lượt tải này còn là lượt đang hiển thị không.
  bool _current(int generation) => mounted && generation == _generation;

  /// Mở truyện từ danh sách "Đang đọc". Danh sách gom mọi nguồn, nên mục đến
  /// từ nguồn khác với nguồn đang chọn được mở bằng một facade riêng của đúng
  /// nguồn đó (không cần đổi nguồn trên app), rồi giải phóng sau khi đóng trang.
  Future<void> _open(BuildContext context, Reading reading) async {
    final api = reading.source == widget.api.source.id
        ? widget.api
        : _apiForSource(reading.source);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          api: api,
          prefs: widget.prefs,
          story: reading.book,
        ),
      ),
    );
    if (api != widget.api) api.dispose();
  }

  /// Facade tạm cho một nguồn cụ thể, khôi phục phiên đã lưu (nếu có) để đọc
  /// truyện lạ nguồn vẫn ghi nhận "Đang đọc" lên đúng máy chủ của nguồn đó.
  MeTruyenApi _apiForSource(String sourceId) {
    final source = SourceRegistry.byId(sourceId);
    final api = MeTruyenApi(
      source: source,
      localReadings: widget.prefs.localReadings,
    );
    final s = widget.prefs.session(source);
    if (s != null) {
      api.restoreSession(
        token: s.token,
        refreshToken: s.refreshToken,
        userId: s.userId,
      );
    }
    return api;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đang đọc')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_readings.isEmpty && _loading) {
      return const _ReadingSkeletonList();
    }
    if (_readings.isEmpty && _error != null) {
      return ErrorView(message: _error!, onRetry: _refresh);
    }
    if (_readings.isEmpty) {
      // Không còn chặn bằng tường đăng nhập: khách vẫn có lịch sử đọc cục bộ,
      // đăng nhập chỉ thêm phần đồng bộ giữa các máy.
      final canSync = widget.api.can.readingSync && !widget.auth.isLoggedIn;
      return EmptyView(
        icon: Icons.auto_stories_outlined,
        message: canSync
            ? 'Bạn chưa đọc truyện nào.\n\n'
                  'Đăng nhập ở tab "Tài khoản" để đồng bộ\n'
                  'lịch sử đọc giữa các thiết bị.'
            : 'Bạn chưa đọc truyện nào.',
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
              onTap: () => _open(context, reading),
            );
          },
        ),
      ),
    );
  }
}

/// Khung xương cho danh sách "Đang đọc" lúc tải lần đầu.
class _ReadingSkeletonList extends StatelessWidget {
  const _ReadingSkeletonList();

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
        const SizedBox(height: 3),
        Text(
          SourceRegistry.byId(reading.source).label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.outlineVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}
