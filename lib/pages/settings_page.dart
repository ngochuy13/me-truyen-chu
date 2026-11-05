import 'dart:io';

import 'package:flutter/material.dart';

import '../models/epub_settings.dart';
import '../services/epub/epub_download_service.dart';
import '../services/epub/epub_library.dart';
import '../services/aggregate/source_api_pool.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import 'download/download_folder.dart';
import 'download/download_sections.dart';
import 'download/downloaded_library.dart';
import 'download/offline_reader.dart';
import 'settings/account_section.dart';
import 'settings/backup_sync_section.dart';
import 'settings/reader_section.dart';

/// Tab "Cài đặt" — **một chỗ duy nhất** cho mọi thứ không phải là đọc:
/// Tài khoản -> Trình đọc -> Tải xuống -> Sao lưu & đồng bộ -> Dọn dẹp.
///
/// Trước đây "Tài khoản" là một tab riêng còn sao lưu/đồng bộ nằm trong tab
/// "Tải xuống" — cái tên chỉ đúng với một nửa nội dung bên trong nó.
class SettingsPage extends StatefulWidget {
  final MeTruyenApi api;

  /// Kho facade theo nguồn — truyện đã tải có thể thuộc nguồn khác nguồn đang
  /// đăng nhập.
  final SourceApiPool pool;
  final Prefs prefs;
  final AuthController auth;
  const SettingsPage({
    super.key,
    required this.api,
    required this.pool,
    required this.prefs,
    required this.auth,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late EpubSettings _settings = widget.prefs.epubSettings;
  late final TextEditingController _path = TextEditingController(
    text: _settings.path,
  );
  late final DownloadedLibrary _library;
  final _service = EpubDownloadService.instance;

  @override
  void initState() {
    super.initState();
    _library = DownloadedLibrary(pathOf: () => _settings.path);
  }

  @override
  void dispose() {
    _library.dispose();
    _path.dispose();
    super.dispose();
  }

  Future<void> _save(EpubSettings next) async {
    setState(() => _settings = next);
    await widget.prefs.saveEpubSettings(next);
    if (!next.enabled) _service.cancelAll();
    _library.reload(); // đổi path -> đọc lại thư mục mới
  }

  Future<void> _pickPath() async {
    final String? picked;
    try {
      picked = await pickDownloadFolder(_settings.path);
    } catch (_) {
      _snack('Nền tảng này không mở được hộp thoại chọn thư mục.');
      return;
    }
    if (picked == null) return; // người dùng bấm huỷ
    _path.text = picked;
    await _save(_settings.copyWith(path: picked));
  }

  Future<void> _openFolder() async {
    try {
      await openDownloadFolder(_settings.path);
    } catch (e) {
      // Không nuốt lỗi im lặng — cho người dùng biết tại sao không mở được.
      _snack('Không mở được thư mục: $e');
    }
  }

  /// Giải phóng bộ nhớ ảnh đã giải mã (đỡ phình RAM khi lướt nhiều bìa).
  void _clearImageCache() {
    final cache = PaintingBinding.instance.imageCache;
    final n = cache.currentSize;
    cache.clear();
    cache.clearLiveImages();
    _snack('Đã xoá cache ảnh ($n ảnh).');
  }

  Future<void> _deleteAll() async {
    final ok = await confirmDelete(
      context,
      'Xoá tất cả truyện đã tải?',
      'Mọi file .epub trong thư mục sẽ bị xoá, không thể hoàn tác.',
    );
    if (!ok) return;
    _service.cancelAll(); // dừng tải đang chạy kẻo tạo lại file
    final count = await deleteEpubLibrary(_settings.path);
    await _library.reload();
    _snack('Đã xoá $count truyện.');
  }

  Future<void> _deleteBook(DownloadedBook book) async {
    final ok = await confirmDelete(
      context,
      'Xoá "${book.title}"?',
      'File .epub sẽ bị xoá.',
    );
    if (!ok) return;
    try {
      await File(book.path).delete();
    } catch (_) {}
    await _library.reload();
  }

  /// Mở đọc offline một truyện đã tải, qua facade của **đúng nguồn** của nó —
  /// id chương và tiến độ gắn theo nguồn, nên không cần đổi nguồn đăng nhập.
  Future<void> _openBook(DownloadedBook book) async {
    // `find` chứ không `pool.of`: id lạ mà lùi về nguồn mặc định là đọc/ghi
    // tiến độ nhầm sang site khác.
    final source = SourceRegistry.find(book.source);
    if (source == null) {
      _snack('Nguồn của truyện này đã bị gỡ khỏi app.');
      return;
    }
    final reader = await buildOfflineReader(
      book: book,
      api: widget.pool.forSource(source),
      prefs: widget.prefs,
    );
    if (!mounted) return;
    if (reader == null) {
      _snack('Truyện này chưa có chương nào để đọc.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => reader));
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: _library.reload,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _library,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            AccountSection(auth: widget.auth, api: widget.api),
            const SizedBox(height: 24),
            ReaderSection(prefs: widget.prefs),
            const SizedBox(height: 24),
            DownloadSettingsSection(
              settings: _settings,
              pathController: _path,
              onEnabledChanged: (v) => _save(_settings.copyWith(enabled: v)),
              onPathSubmitted: (v) => _save(_settings.copyWith(path: v)),
              onResetPath: () {
                _path.text = EpubSettings.defaultPath;
                _save(_settings.copyWith(path: EpubSettings.defaultPath));
              },
              onPickPath: _pickPath,
            ),
            const SizedBox(height: 24),
            DownloadingSection(onCancel: _service.cancel),
            const SizedBox(height: 24),
            DownloadedSection(
              books: _library.books,
              loading: _library.loading,
              onOpenFolder: _openFolder,
              onOpen: _openBook,
              onDelete: _deleteBook,
            ),
            const SizedBox(height: 24),
            BackupSyncSection(prefs: widget.prefs),
            const SizedBox(height: 24),
            CleanupSection(
              onClearImageCache: _clearImageCache,
              onDeleteAll: _library.books.isEmpty ? null : _deleteAll,
            ),
          ],
        ),
      ),
    );
  }
}
