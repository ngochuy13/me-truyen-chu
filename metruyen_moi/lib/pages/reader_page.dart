import 'package:flutter/material.dart';

import '../models/chapter_content.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../widgets/status_views.dart';

/// Trình đọc chương native: tải + giải mã nội dung ngay trong app,
/// cho phép chỉnh cỡ chữ và chuyển chương trước/sau.
class ReaderPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final int chapterId;
  final String storyName;

  const ReaderPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.chapterId,
    required this.storyName,
  });

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ScrollController _scroll = ScrollController();

  late int _chapterId = widget.chapterId;
  ChapterContent? _content;
  bool _loading = true;
  String? _error;
  late double _fontSize = widget.prefs.fontSize;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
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
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Lỗi tải chương: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goTo(int? id) {
    if (id == null) return;
    setState(() => _chapterId = id);
    _load();
  }

  void _changeFont(double delta) {
    setState(() => _fontSize = (_fontSize + delta).clamp(14, 30));
    widget.prefs.saveFontSize(_fontSize);
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.storyName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14)),
            if (content != null)
              Text('Chương ${content.index}',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.normal)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Giảm cỡ chữ',
            onPressed: () => _changeFont(-2),
            icon: const Icon(Icons.text_decrease),
          ),
          IconButton(
            tooltip: 'Tăng cỡ chữ',
            onPressed: () => _changeFont(2),
            icon: const Icon(Icons.text_increase),
          ),
        ],
      ),
      body: _buildBody(content),
      bottomNavigationBar: content == null ? null : _navBar(content),
    );
  }

  Widget _buildBody(ChapterContent? content) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (content == null || content.isEmpty) {
      return EmptyView(
        icon: content?.isLocked == true ? Icons.lock_outline : Icons.article_outlined,
        message: content?.isLocked == true
            ? 'Chương này cần mở khoá (VIP).'
            : 'Chương chưa có nội dung.',
      );
    }
    return Scrollbar(
      controller: _scroll,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        itemCount: content.paragraphs.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                content.name.isEmpty ? 'Chương ${content.index}' : content.name,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              content.paragraphs[i - 1],
              style: TextStyle(fontSize: _fontSize, height: 1.7),
            ),
          );
        },
      ),
    );
  }

  Widget _navBar(ChapterContent content) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    content.prevId == null ? null : () => _goTo(content.prevId),
                icon: const Icon(Icons.chevron_left),
                label: const Text('Chương trước'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed:
                    content.nextId == null ? null : () => _goTo(content.nextId),
                icon: const Icon(Icons.chevron_right),
                label: const Text('Chương sau'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
