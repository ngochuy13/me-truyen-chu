import 'dart:io';
import 'dart:isolate';

import '../metruyen_api.dart';
import 'epub_chapter_fetcher.dart';
import 'epub_job.dart';
import 'epub_manifest.dart';
import 'epub_store.dart';

/// Tải một truyện về file epub: đọc sổ cũ, liệt kê lại chương, tải phần còn
/// thiếu theo từng loạt [batchSize] và ghi lại file sau mỗi loạt.
class EpubBookDownloader {
  EpubBookDownloader({
    required this.api,
    required this.dir,
    required this.isCancelled,
    required this.hasWifi,
    required this.onStatus,
  }) : _fetcher = EpubChapterFetcher(api: api, isCancelled: isCancelled);

  static const int batchSize = 10;

  final MeTruyenApi api;

  /// Thư mục lưu epub.
  final Directory dir;
  final bool Function() isCancelled;
  final bool Function() hasWifi;
  final void Function(EpubJobStatus?) onStatus;

  final EpubChapterFetcher _fetcher;
  static const EpubStore _store = EpubStore();

  Future<EpubBookResult> run(EpubJob job) async {
    final book = job.book;
    final file = _store.epubFile(dir, book.name, book.id);

    // Chỉ đọc sổ trước: lượt dò chương mới lúc mở app đi qua đây cho cả
    // truyện đã đủ, inflate cả file khi chẳng có gì để tải là phí CPU.
    // `const EpubStore()` dựng ngay trong closure, KHÔNG dùng field: chạm vào
    // field là bắt `this` (giữ api -> http.Client) -> Isolate.run ném
    // "object is unsendable".
    final existing = await Isolate.run(
      () => const EpubStore().readManifestSync(file),
    );
    final manifest = existing ?? EpubManifest.fresh(job.sourceId, book);
    _emit(job, EpubPhase.listing, manifest);

    // Làm mới danh sách chương (bắt cả chương vừa ra) rồi gộp vào sổ.
    try {
      final all = await _fetcher.fetchAll(book.id);
      if (all.isNotEmpty) manifest.mergeChapters(all);
    } on ApiException {
      // Mất mạng lúc liệt kê -> tải tiếp theo sổ đã có (nếu có).
    }
    if (isCancelled()) return EpubBookResult.done;

    if (!manifest.hasPending) {
      // Truyện mới tinh mà nguồn chưa có chương: vẫn dựng file rỗng như cũ.
      if (existing == null) {
        await _store.writeBook(file, manifest, const {}, null);
        _emit(job, EpubPhase.done, manifest);
        return EpubBookResult.done;
      }
      // Không có gì mới: không ghi lại file, cũng không báo "xong" — báo là
      // màn Cài đặt quét lại cả thư mục, mỗi truyện đã đủ một lần.
      onStatus(null);
      return EpubBookResult.done;
    }

    // Lượt tải theo cửa sổ ("N chương từ chương đang đọc") bỏ qua truyện đã đủ
    // dải: file đã lưu nhưng chương trong dải đều đã tải -> không ghi lại, báo
    // rảnh để queue đi tiếp.
    if (job.fromIndex != null &&
        manifest.pendingWithin(job.fromIndex, job.count).isEmpty) {
      onStatus(null);
      return EpubBookResult.done;
    }
    return _downloadPending(job, file, manifest);
  }

  Future<EpubBookResult> _downloadPending(
    EpubJob job,
    File file,
    EpubManifest manifest,
  ) async {
    // Load epub cũ: inflate toàn bộ zip + decode từng chương xhtml là CPU nặng —
    // chạy isolate như đường mở ebook (reader_page) để không đơ UI khi nối tải.
    final loaded = await Isolate.run(() => const EpubStore().load(file));
    final bodies = loaded?.chapters ?? <int, String>{};
    final cover =
        loaded?.coverBytes ??
        await EpubChapterFetcher.fetchCover(manifest.coverUrl);

    while (!isCancelled()) {
      // Lượt tải theo cửa sổ lấy đúng dải [from, from+count); đường cũ
      // (from == null) lấy toàn bộ sổ như trước.
      final remaining = job.fromIndex == null
          ? manifest.pending
          : manifest.pendingWithin(job.fromIndex, job.count);
      final batch = remaining.take(batchSize).toList();
      if (batch.isEmpty) break;
      _emit(job, EpubPhase.downloading, manifest);
      final wall = await _fetcher.downloadBatch(batch, bodies);
      await _store.writeBook(file, manifest, bodies, cover);
      if (!wall) continue;
      // Mất WiFi -> tạm dừng, giữ trong hàng đợi để tự tải tiếp khi có WiFi.
      if (!hasWifi()) return EpubBookResult.pausedNoWifi;
      _emit(
        job,
        EpubPhase.error,
        manifest,
        message:
            'Tạm dừng ở chương ${batch.first.index} (máy chủ giới hạn '
            'tần suất). Bấm Tải tiếp / mở đọc lại để tải nốt.',
      );
      return EpubBookResult.error;
    }
    if (!isCancelled()) _emit(job, EpubPhase.done, manifest);
    return EpubBookResult.done;
  }

  void _emit(EpubJob job, EpubPhase phase, EpubManifest m, {String? message}) =>
      onStatus(
        EpubJobStatus.of(
          job.book,
          phase,
          m: m,
          from: job.fromIndex,
          count: job.count,
          message: message,
        ),
      );
}
