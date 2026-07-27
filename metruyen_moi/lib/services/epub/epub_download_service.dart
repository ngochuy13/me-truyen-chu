import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/chapter.dart';
import '../../models/story.dart';
import '../metruyen_api.dart';
import '../prefs.dart';
import 'epub_builder.dart';
import 'epub_manifest.dart';
import 'epub_store.dart';

enum EpubPhase { listing, downloading, done, error }

/// Tiến trình tải của truyện đang xử lý — cho trang cấu hình hiển thị.
class EpubJobStatus {
  final String bookId;
  final String title;
  final int done;
  final int total;
  final EpubPhase phase;
  final String? message;

  const EpubJobStatus({
    required this.bookId,
    required this.title,
    required this.done,
    required this.total,
    required this.phase,
    this.message,
  });
}

/// Tự tải các chương của truyện đang đọc về file EPUB, theo hàng đợi, mỗi vòng
/// tối đa 10 chương, chương đã tải thì bỏ qua, còn thiếu thì tải tiếp.
///
/// Singleton vì trigger nằm ở trình đọc còn cấu hình/nghe tiến trình nằm ở tài
/// khoản — dùng chung một hàng đợi & trạng thái, khỏi truyền qua nhiều tầng.
class EpubDownloadService {
  EpubDownloadService._();
  static final EpubDownloadService instance = EpubDownloadService._();

  static const int batchSize = 10;
  static const int _pageCap = 1000;

  final EpubStore _store = const EpubStore();

  /// Trạng thái công việc hiện tại (null = rảnh).
  final ValueNotifier<EpubJobStatus?> status = ValueNotifier(null);

  /// Tên các truyện đang chờ tới lượt tải (không gồm truyện đang tải).
  final ValueNotifier<List<String>> pending = ValueNotifier(const []);

  MeTruyenApi? _api;
  Prefs? _prefs;

  final List<Story> _queue = [];
  final Set<String> _queued = {}; // bookId trong hàng đợi/đang chạy -> khỏi trùng
  bool _running = false;
  int _gen = 0; // tăng để huỷ mọi việc đang chạy (đổi nguồn / tắt tính năng)

  void configure({required MeTruyenApi api, required Prefs prefs}) {
    _api = api;
    _prefs = prefs;
  }

  /// Gọi khi bắt đầu đọc một truyện. Chỉ chạy nếu người dùng đã bật tính năng.
  void onRead(Story book) {
    final prefs = _prefs;
    if (prefs == null || !prefs.epubSettings.enabled || book.id.isEmpty) return;
    if (!_queued.add(book.id)) return; // đã có trong hàng đợi
    _queue.add(book);
    _syncPending();
    _process();
  }

  /// Dừng và xoá hàng đợi (đổi nguồn truyện hoặc tắt tính năng).
  void cancelAll() {
    _gen++;
    _queue.clear();
    _queued.clear();
    _running = false;
    status.value = null;
    _syncPending();
  }

  void _syncPending() =>
      pending.value = [for (final b in _queue) b.name];

  Future<void> _process() async {
    if (_running) return;
    _running = true;
    final gen = _gen;
    while (_queue.isNotEmpty && gen == _gen) {
      final book = _queue.removeAt(0);
      _syncPending();
      try {
        await _downloadBook(book, gen);
      } catch (e) {
        _emit(book, EpubPhase.error, message: '$e');
      } finally {
        _queued.remove(book.id);
      }
    }
    if (gen == _gen) _running = false;
  }

  Future<void> _downloadBook(Story book, int gen) async {
    final api = _api!;
    final settings = _prefs!.epubSettings;
    if (!settings.enabled) return;
    final sourceId = api.source.id;
    final file = _store.epubFile(Directory(settings.path), book.name, book.id);

    final loaded = await _store.load(file);
    final manifest = loaded?.manifest ?? EpubManifest.fresh(sourceId, book);
    final bodies = loaded?.chapters ?? <int, String>{};
    Uint8List? cover = loaded?.coverBytes;
    final coverMime = (manifest.coverUrl ?? '').toLowerCase().endsWith('.png')
        ? 'image/png'
        : 'image/jpeg';

    _emit(book, EpubPhase.listing, m: manifest);

    // Làm mới danh sách chương (bắt cả chương vừa ra) rồi gộp vào sổ.
    try {
      final all = await _fetchAllChapters(api, book.id, sourceId);
      if (all.isNotEmpty) manifest.mergeChapters(all);
    } on ApiException {
      // Mất mạng lúc liệt kê -> tải tiếp theo sổ đã có (nếu có).
    }
    if (_stale(gen, sourceId)) return;

    if (!manifest.hasPending) {
      await _rebuild(file, manifest, bodies, cover, coverMime);
      _emit(book, EpubPhase.done, m: manifest);
      return;
    }

    cover ??= await _tryFetchCover(manifest.coverUrl);

    while (!_stale(gen, sourceId)) {
      final batch = manifest.pending.take(batchSize).toList();
      if (batch.isEmpty) break;
      _emit(book, EpubPhase.downloading, m: manifest);
      final ok = await _downloadBatch(api, batch, bodies, gen);
      await _rebuild(file, manifest, bodies, cover, coverMime);
      if (!ok) {
        _emit(book, EpubPhase.error, m: manifest, message: 'Lỗi mạng — sẽ tải tiếp khi đọc lại');
        return;
      }
    }
    if (!_stale(gen, sourceId)) _emit(book, EpubPhase.done, m: manifest);
  }

  /// Tải nội dung một loạt chương (tuần tự cho nhẹ máy chủ). Trả `false` nếu gặp
  /// lỗi mạng để dừng lại; chương khoá/không nội dung được đánh dấu để khỏi lặp.
  Future<bool> _downloadBatch(
    MeTruyenApi api,
    List<EpubChapterEntry> batch,
    Map<int, String> bodies,
    int gen,
  ) async {
    for (final ch in batch) {
      if (gen != _gen) return false;
      try {
        final content = await api.fetchChapterContent(ch.id);
        if (content.isLocked || content.isEmpty) {
          ch.locked = true;
          continue;
        }
        final title = content.name.isNotEmpty
            ? content.name
            : (ch.name.isEmpty ? 'Chương ${ch.index}' : ch.name);
        bodies[ch.index] = EpubBuilder.chapterXhtml(
          title: title,
          paragraphs: content.paragraphs,
        );
        if (content.name.isNotEmpty) ch.name = content.name;
        ch.downloaded = true;
      } on ApiException {
        return false;
      }
    }
    return true;
  }

  Future<List<Chapter>> _fetchAllChapters(
    MeTruyenApi api,
    String bookId,
    String sourceId,
  ) async {
    final all = <Chapter>[];
    final seen = <String>{};
    for (var page = 1; page <= _pageCap; page++) {
      if (api.source.id != sourceId) break;
      final list = await api.fetchChapters(bookId, page: page);
      if (list.isEmpty) break;
      final fresh = list.where((c) => seen.add(c.id)).toList();
      if (fresh.isEmpty) break; // API lặp lại trang đầu khi hết chương
      all.addAll(fresh);
    }
    return all;
  }

  Future<Uint8List?> _tryFetchCover(String? url) async {
    if (url == null || url.isEmpty) return null;
    try {
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return res.bodyBytes;
      }
    } catch (_) {
      // Không có bìa cũng chẳng sao.
    }
    return null;
  }

  Future<void> _rebuild(
    File file,
    EpubManifest manifest,
    Map<int, String> bodies,
    Uint8List? cover,
    String coverMime,
  ) async {
    final bytes = EpubBuilder.build(
      manifest: manifest,
      chapters: bodies,
      coverBytes: cover,
      coverMime: coverMime,
      modified: DateTime.now(),
    );
    await _store.write(file, bytes);
  }

  bool _stale(int gen, String sourceId) =>
      gen != _gen || (_api?.source.id ?? sourceId) != sourceId;

  void _emit(
    Story book,
    EpubPhase phase, {
    EpubManifest? m,
    String? message,
  }) {
    status.value = EpubJobStatus(
      bookId: book.id,
      title: book.name,
      done: m?.doneCount ?? 0,
      total: m?.totalCount ?? 0,
      phase: phase,
      message: message,
    );
  }
}
