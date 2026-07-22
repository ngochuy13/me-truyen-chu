import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/status_views.dart';

/// Chủ đề nền cho trình đọc.
class _ReaderTheme {
  final String name;
  final Color bg;
  final Color text;
  const _ReaderTheme(this.name, this.bg, this.text);
}

const _readerThemes = [
  _ReaderTheme('Sáng', Color(0xFFFDFDFB), Color(0xFF1A1A1A)),
  _ReaderTheme('Vàng', Color(0xFFF3E9D2), Color(0xFF4A3B28)),
  _ReaderTheme('Tối', Color(0xFF16181C), Color(0xFFD6D6D6)),
];

/// Trình đọc chương native: tải + giải mã nội dung ngay trong app, cho phép
/// chỉnh cỡ chữ, chế độ nền và chuyển chương trước/sau.
///
/// Backend mới không trả `next`/`previous` -> ta tải một lần danh sách chương
/// rút gọn (`/chapter/select-list`) để biết chương liền kề.
class ReaderPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final String chapterId;
  final String bookId;
  final String storyName;

  const ReaderPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.chapterId,
    required this.bookId,
    required this.storyName,
  });

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ScrollController _scroll = ScrollController();

  late String _chapterId = widget.chapterId;
  ChapterContent? _content;
  List<ChapterNavItem> _nav = const []; // danh sách chương để điều hướng
  bool _loading = true;
  String? _error;
  late double _fontSize = widget.prefs.fontSize;
  late int _themeIndex = widget.prefs.readerTheme.clamp(
    0,
    _readerThemes.length - 1,
  );

  _ReaderTheme get _t => _readerThemes[_themeIndex];

  int get _navIndex => _nav.indexWhere((c) => c.id == _chapterId);

  /// Ưu tiên hàng xóm trong select-list (metruyenchu); nếu không có thì dùng
  /// `previous`/`next` trả kèm nội dung (metruyencv).
  String? get _prevId {
    final i = _navIndex;
    if (i > 0) return _nav[i - 1].id;
    return _content?.prevId;
  }

  String? get _nextId {
    final i = _navIndex;
    if (i >= 0 && i < _nav.length - 1) return _nav[i + 1].id;
    return _content?.nextId;
  }

  @override
  void initState() {
    super.initState();
    _loadNav();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadNav() async {
    try {
      final nav = await widget.api.fetchChapterSelectList(widget.bookId);
      if (mounted) setState(() => _nav = nav);
    } on ApiException {
      // Không sao — chỉ mất nút chuyển chương.
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final content = await widget.api.fetchChapterContent(_chapterId);
      if (!mounted) return;
      setState(() => _content = content);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      // Ghi nhận vào lịch sử đọc trên máy chủ (nếu đã đăng nhập).
      widget.api.trackReading(widget.bookId, _chapterId, content.index);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Lỗi tải chương: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goTo(String? id) {
    if (id == null) return;
    setState(() => _chapterId = id);
    _load();
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) {
          void apply(VoidCallback fn) {
            setState(fn);
            setSheet(() {});
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cỡ chữ', style: Theme.of(context).textTheme.titleSmall),
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () => apply(() => _changeFont(-1)),
                      icon: const Icon(Icons.remove),
                    ),
                    Expanded(
                      child: Slider(
                        value: _fontSize,
                        min: 14,
                        max: 30,
                        divisions: 16,
                        label: _fontSize.round().toString(),
                        onChanged: (v) => apply(() {
                          _fontSize = v;
                          widget.prefs.saveFontSize(v);
                        }),
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => apply(() => _changeFont(1)),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Nền đọc', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < _readerThemes.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: _ThemeSwatch(
                          theme: _readerThemes[i],
                          selected: i == _themeIndex,
                          onTap: () => apply(() {
                            _themeIndex = i;
                            widget.prefs.saveReaderTheme(i);
                          }),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _changeFont(double delta) {
    _fontSize = (_fontSize + delta).clamp(14, 30);
    widget.prefs.saveFontSize(_fontSize);
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final onBg = _t.text;
    return Scaffold(
      backgroundColor: _t.bg,
      appBar: AppBar(
        backgroundColor: _t.bg,
        foregroundColor: onBg,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.storyName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: onBg),
            ),
            if (content != null)
              Text(
                'Chương ${content.index}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: onBg.withValues(alpha: 0.6),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cài đặt hiển thị',
            onPressed: _openSettings,
            icon: const Icon(Icons.text_format_rounded),
          ),
        ],
      ),
      body: _buildBody(content),
      bottomNavigationBar: content == null ? null : _navBar(),
    );
  }

  Widget _buildBody(ChapterContent? content) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: _t.text.withValues(alpha: 0.5)),
      );
    }
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (content == null || content.isEmpty) {
      return EmptyView(
        icon: content?.isLocked == true
            ? Icons.lock_outline
            : Icons.article_outlined,
        message: content?.isLocked == true
            ? 'Chương này cần mở khoá (VIP).'
            : 'Chương chưa có nội dung.',
      );
    }
    return Scrollbar(
      controller: _scroll,
      child: ContentWidth(
        maxWidth: 760,
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 40),
          itemCount: content.paragraphs.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  content.name.isEmpty
                      ? 'Chương ${content.index}'
                      : content.name,
                  style: TextStyle(
                    color: _t.text,
                    fontSize: _fontSize + 4,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                content.paragraphs[i - 1],
                style: AppTheme.readerFont(fontSize: _fontSize, color: _t.text),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _navBar() {
    final prevId = _prevId;
    final nextId = _nextId;
    return Container(
      color: _t.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: _t.text),
                  onPressed: prevId == null ? null : () => _goTo(prevId),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Trước'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: nextId == null ? null : () => _goTo(nextId),
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Chương sau'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  final _ReaderTheme theme;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeSwatch({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: theme.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).dividerColor,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: Center(
              child: Text(
                'A',
                style: TextStyle(
                  color: theme.text,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(theme.name, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
