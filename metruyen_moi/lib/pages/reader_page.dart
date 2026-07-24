import 'dart:async';

import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/story.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/reader/reader_settings.dart';
import '../utils/responsive.dart';
import '../widgets/status_views.dart';
import 'reader/reader_scroll_keeper.dart';
import 'reader/reader_settings_sheet.dart';

/// Trình đọc chương native: tải + giải mã nội dung ngay trong app, cho phép
/// chỉnh cỡ chữ, chế độ nền và chuyển chương trước/sau.
///
/// Backend mới không trả `next`/`previous` -> ta tải một lần danh sách chương
/// rút gọn (`/chapter/select-list`) để biết chương liền kề.
class ReaderPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final String chapterId;

  /// Truyện đang đọc — mang cả ảnh chụp gọn để ghi vào "Đang đọc" cục bộ.
  final Story book;

  const ReaderPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.chapterId,
    required this.book,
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
  late ReaderSettings _settings = widget.prefs.readerSettings;

  /// Nhớ chỗ đọc dở trong chương.
  late final ReaderScrollKeeper _keeper;

  ReaderTheme get _t => _settings.theme;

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
    _keeper = ReaderScrollKeeper(
      controller: _scroll,
      store: widget.prefs.progress,
      source: widget.api.source,
      bookId: widget.book.id,
    );
    _loadNav();
    _load();
  }

  @override
  void dispose() {
    _keeper.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadNav() async {
    try {
      final nav = await widget.api.fetchChapterSelectList(widget.book.id);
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
      // Ghi nhận "đang đọc": nguồn đồng bộ -> lên máy chủ, nguồn không đồng bộ
      // -> lưu cục bộ. Facade tự chọn theo khả năng của nguồn.
      widget.api.recordReading(widget.book, _chapterId, content.index);
      // Cố ý không `await`: khung hình chỉ dựng được sau khi `_load` nhả
      // luồng và `_loading` về false — chờ ở đây là kẹt cứng ở vòng quay.
      unawaited(_keeper.restore(_chapterId));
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
    _keeper.flush(); // chốt tiến độ chương hiện tại trước khi rời đi
    setState(() => _chapterId = id);
    _load();
  }

  void _openSettings() => showReaderSettings(
    context,
    settings: _settings,
    onChanged: (next) {
      widget.prefs.saveReaderSettings(next);
      setState(() => _settings = next);
    },
  );

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final onBg = _t.text;
    // Chỗ đọc dở tính theo pixel nên chỉ đúng với đúng bố cục đang hiển thị.
    _keeper.useLayout(_settings.layoutSignature(MediaQuery.sizeOf(context).width));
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
              widget.book.name,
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
            icon: const Icon(Icons.settings_outlined),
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
                  style: _settings.titleStyle,
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                content.paragraphs[i - 1],
                style: _settings.paragraphStyle,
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
