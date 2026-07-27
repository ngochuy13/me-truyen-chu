import 'dart:io';

import 'package:flutter/material.dart';

import '../models/epub_settings.dart';
import '../services/epub/epub_download_service.dart';
import '../services/epub/epub_store.dart';
import '../services/prefs.dart';
import 'download/download_sections.dart';

/// Tab "Tải xuống": cấu hình tự tải + truyện đang tải + truyện đã tải về máy.
class DownloadPage extends StatefulWidget {
  final Prefs prefs;
  const DownloadPage({super.key, required this.prefs});

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  late EpubSettings _settings = widget.prefs.epubSettings;
  late final TextEditingController _path =
      TextEditingController(text: _settings.path);
  final _service = EpubDownloadService.instance;

  List<DownloadedBook> _downloaded = const [];
  bool _loadingList = true;

  @override
  void initState() {
    super.initState();
    // Tải xong một truyện -> làm mới danh sách "đã tải".
    _service.status.addListener(_onStatus);
    _loadList();
  }

  @override
  void dispose() {
    _service.status.removeListener(_onStatus);
    _path.dispose();
    super.dispose();
  }

  void _onStatus() {
    if (_service.status.value?.phase == EpubPhase.done) _loadList();
  }

  Future<void> _save(EpubSettings next) async {
    setState(() => _settings = next);
    await widget.prefs.saveEpubSettings(next);
    if (!next.enabled) _service.cancelAll();
    _loadList(); // đổi path -> đọc lại thư mục mới
  }

  Future<void> _loadList() async {
    setState(() => _loadingList = true);
    final books = <DownloadedBook>[];
    final dir = Directory(_settings.path);
    if (await dir.exists()) {
      const store = EpubStore();
      await for (final e in dir.list()) {
        if (e is! File || !e.path.toLowerCase().endsWith('.epub')) continue;
        final m = await store.readManifest(e);
        if (m == null) continue;
        books.add(DownloadedBook(
          title: m.title,
          author: m.author,
          bookId: m.bookId,
          source: m.source,
          coverUrl: m.coverUrl,
          done: m.doneCount,
          total: m.totalCount,
          path: e.path,
          sizeBytes: await e.length(),
        ));
      }
    }
    books.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (mounted) {
      setState(() {
        _downloaded = books;
        _loadingList = false;
      });
    }
  }

  Future<void> _openFolder() async {
    try {
      await Directory(_settings.path).create(recursive: true);
      if (Platform.isMacOS) await Process.run('open', [_settings.path]);
    } catch (_) {/* mở không được cũng thôi */}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tải xuống'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: _loadList,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          DownloadSettingsSection(
            settings: _settings,
            pathController: _path,
            onEnabledChanged: (v) => _save(_settings.copyWith(enabled: v)),
            onPathSubmitted: (v) => _save(_settings.copyWith(path: v)),
            onResetPath: () {
              _path.text = EpubSettings.defaultPath;
              _save(_settings.copyWith(path: EpubSettings.defaultPath));
            },
          ),
          const SizedBox(height: 24),
          const DownloadingSection(),
          const SizedBox(height: 24),
          DownloadedSection(
            books: _downloaded,
            loading: _loadingList,
            onOpenFolder: _openFolder,
          ),
        ],
      ),
    );
  }
}
