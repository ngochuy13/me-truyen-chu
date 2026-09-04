import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/epub_settings.dart';
import '../models/story.dart';
import '../services/epub/epub_download_service.dart';
import '../services/epub/epub_manifest.dart';
import '../services/epub/epub_store.dart';
import '../services/auth.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import 'download/download_sections.dart';
import 'settings/account_section.dart';
import 'settings/backup_sync_section.dart';
import 'reader_page.dart';

/// Tab "Cài đặt" — **một chỗ duy nhất** cho mọi thứ không phải là đọc:
/// Tài khoản -> Tải xuống -> Sao lưu & đồng bộ -> Dọn dẹp.
///
/// Trước đây "Tài khoản" là một tab riêng còn sao lưu/đồng bộ nằm trong tab
/// "Tải xuống" — cái tên chỉ đúng với một nửa nội dung bên trong nó.
class SettingsPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final AuthController auth;
  const SettingsPage({
    super.key,
    required this.api,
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

  /// In-flight guard: nếu một lượt quét thư mục đang chạy thì tái dùng future
  /// đó thay vì chạy song song (tốn tài nguyên + kết quả cũ dễ đè bản mới).
  Future<void> _loadList() {
    final inFlight = _scanFuture;
    if (inFlight != null) return inFlight;
    return _scanFuture = _doLoadList().whenComplete(() => _scanFuture = null);
  }

  Future<void>? _scanFuture;

  Future<void> _doLoadList() async {
    setState(() => _loadingList = true);
    // Đọc thư mục + giải nén manifest (inflate cả file) về chạy ngoài main
    // isolate — đúng chuỗi nối tiếp qua từng .epub, nhiều file lớn thì jank UI.
    //
    // `path` phải là biến cục bộ: đọc thẳng `_settings.path` trong closure sẽ
    // bắt luôn `this` (State -> Element tree -> ui.Image/kênh nền tảng) và
    // Isolate.run ném "Illegal argument in isolate message: object is unsendable".
    final path = _settings.path;
    final List<DownloadedBook> books;
    try {
      books = await _scanLibrary(path);
    } catch (e) {
      // Quét thư mục hỏng (quyền, path rác, epub lỗi) không được để cờ loading
      // treo vĩnh viễn — _onStatus gọi lại hàm này mỗi lần tải xong một truyện.
      if (mounted) setState(() => _loadingList = false);
      debugPrint('Quét thư mục tải xuống thất bại: $e');
      return;
    }
    if (mounted) {
      setState(() {
        _downloaded = books;
        _loadingList = false;
      });
    }
  }

  /// Quét thư mục [path] ngoài main isolate: liệt kê `.epub` + giải nén manifest.
  ///
  /// Là hàm **static**: closure gửi sang isolate chỉ được bắt biến cục bộ. Chạm
  /// vào bất kỳ field nào của State là bắt luôn `this` -> `_service` -> `_api`
  /// -> `_serverReadCooldown` (Timer) và Isolate.run ném "object is unsendable".
  static Future<List<DownloadedBook>> _scanLibrary(String path) {
    return Isolate.run(() {
      final result = <DownloadedBook>[];
      final dir = Directory(path);
      if (dir.existsSync()) {
        const store = EpubStore();
        for (final e in dir.listSync()) {
          if (e is! File || !e.path.toLowerCase().endsWith('.epub')) continue;
          final m = store.readManifestSync(e);
          if (m == null) continue;
          result.add(
            DownloadedBook(
              title: m.title,
              author: m.author,
              bookId: m.bookId,
              source: m.source,
              coverUrl: m.coverUrl,
              done: m.doneCount,
              total: m.totalCount,
              path: e.path,
              sizeBytes: e.lengthSync(),
            ),
          );
        }
      }
      result.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
      return result;
    });
  }

  /// Chọn thư mục lưu bằng hộp thoại của hệ điều hành.
  Future<void> _pickPath() async {
    // Chỉ gợi ý thư mục hiện tại khi nó có thật, kẻo hộp thoại lỗi vì path rác.
    final current = _settings.path;
    final start = await Directory(current).exists() ? current : null;
    String? picked;
    try {
      picked = await FilePicker.getDirectoryPath(
        dialogTitle: 'Chọn thư mục lưu truyện',
        initialDirectory: start,
        lockParentWindow: true,
      );
    } catch (_) {
      if (mounted) _snack('Nền tảng này không mở được hộp thoại chọn thư mục.');
      return;
    }
    if (picked == null || picked.isEmpty) return; // người dùng bấm huỷ
    _path.text = picked;
    await _save(_settings.copyWith(path: picked));
  }

  Future<void> _openFolder() async {
    try {
      await Directory(_settings.path).create(recursive: true);
      if (Platform.isMacOS) await Process.run('open', [_settings.path]);
    } catch (e) {
      // Không nuốt lỗi im lặng — cho người dùng biết tại sao không mở được.
      if (mounted) _snack('Không mở được thư mục: $e');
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
    if (await _confirm(
          'Xoá tất cả truyện đã tải?',
          'Mọi file .epub trong thư mục sẽ bị xoá, không thể hoàn tác.',
        ) !=
        true) {
      return;
    }
    _service.cancelAll(); // dừng tải đang chạy kẻo tạo lại file
    var count = 0;
    final dir = Directory(_settings.path);
    if (await dir.exists()) {
      await for (final e in dir.list()) {
        if (e is File && e.path.toLowerCase().endsWith('.epub')) {
          try {
            await e.delete();
            count++;
          } catch (_) {}
        }
      }
    }
    await _loadList();
    if (mounted) _snack('Đã xoá $count truyện.');
  }

  Future<void> _deleteBook(DownloadedBook book) async {
    if (await _confirm('Xoá "${book.title}"?', 'File .epub sẽ bị xoá.') !=
        true) {
      return;
    }
    try {
      await File(book.path).delete();
    } catch (_) {}
    await _loadList();
  }

  // ----- Sao lưu & Đồng bộ -----

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Xoá'),
        ),
      ],
    ),
  );

  /// Mở đọc offline một truyện đã tải: dựng Story + danh sách chương từ manifest,
  /// vào ĐÚNG chương đang đọc dở (không nhảy về chương 1, khỏi ghi đè tiến độ).
  Future<void> _openBook(DownloadedBook book) async {
    // Id chương và tiến độ gắn theo nguồn -> phải đúng nguồn mới đọc/ghi đúng.
    if (book.source != widget.api.source.id) {
      final label = SourceRegistry.byId(book.source).label;
      _snack('Truyện thuộc nguồn "$label" — đổi sang nguồn đó để đọc.');
      return;
    }
    // Đọc + giải nén manifest về chạy ngoài main isolate (inflate cả file +
    // jsonDecode) — khoảnh khắc này đang chờ mở reader, đừng nghẽn frame UI.
    final manifest = await Isolate.run(
      () => const EpubStore().readManifestSync(File(book.path)),
    );
    final done =
        manifest?.chapters.where((c) => c.downloaded).toList() ?? const [];
    if (!mounted) return;
    if (manifest == null || done.isEmpty) {
      _snack('Truyện này chưa có chương nào để đọc.');
      return;
    }
    final startId = await _resumeChapterId(
      book.bookId,
      manifest,
      done.first.id,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderPage(
          api: widget.api,
          prefs: widget.prefs,
          chapterId: startId,
          book: _storyOf(manifest),
          chapters: _chaptersOf(manifest),
        ),
      ),
    );
  }

  /// Chương mở lại: ưu tiên chương đang đọc dở (nếu có trong sổ), không thì
  /// chương [fallback]. Bọc lỗi vì tra tiến độ có thể cần mạng.
  Future<String> _resumeChapterId(
    String bookId,
    EpubManifest manifest,
    String fallback,
  ) async {
    try {
      final cid = (await widget.api.fetchBookProgress(bookId))?.chapterId;
      if (cid != null &&
          cid.isNotEmpty &&
          manifest.chapters.any((c) => c.id == cid)) {
        return cid;
      }
    } catch (_) {
      /* offline / lỗi -> dùng fallback */
    }
    return fallback;
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Story _storyOf(EpubManifest m) => Story(
    id: m.bookId,
    name: m.title,
    slug: '',
    synopsis: '',
    author: m.author,
    statusName: '',
    latestIndex: m.totalCount,
    poster: Poster(url: m.coverUrl),
  );

  List<Chapter> _chaptersOf(EpubManifest m) => [
    for (final c in m.chapters)
      Chapter(
        id: c.id,
        name: c.name,
        index: c.index,
        wordCount: 0,
        viewCount: 0,
        isLocked: c.locked,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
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
          AccountSection(auth: widget.auth, api: widget.api),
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
            books: _downloaded,
            loading: _loadingList,
            onOpenFolder: _openFolder,
            onOpen: _openBook,
            onDelete: _deleteBook,
          ),
          const SizedBox(height: 24),
          BackupSyncSection(prefs: widget.prefs),
          const SizedBox(height: 24),
          CleanupSection(
            onClearImageCache: _clearImageCache,
            onDeleteAll: _downloaded.isEmpty ? null : _deleteAll,
          ),
        ],
      ),
    );
  }
}
