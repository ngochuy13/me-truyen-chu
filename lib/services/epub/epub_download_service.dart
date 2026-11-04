import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/story.dart';
import '../metruyen_api.dart';
import '../prefs.dart';
import 'epub_book_downloader.dart';
import 'epub_job.dart';
import 'epub_library.dart';
import 'wifi_watcher.dart';

export 'epub_job.dart' show EpubJobStatus, EpubPendingJob, EpubPhase;

/// Tự tải các chương của truyện đang đọc về file EPUB, theo hàng đợi, mỗi vòng
/// tối đa [EpubBookDownloader.batchSize] chương, chương đã tải thì bỏ qua, còn
/// thiếu thì tải tiếp.
///
/// Singleton vì trigger nằm ở trình đọc còn cấu hình/nghe tiến trình nằm ở tài
/// khoản — dùng chung một hàng đợi & trạng thái, khỏi truyền qua nhiều tầng.
class EpubDownloadService {
  EpubDownloadService._();
  static final EpubDownloadService instance = EpubDownloadService._();

  /// Trạng thái công việc hiện tại (null = rảnh).
  final ValueNotifier<EpubJobStatus?> status = ValueNotifier(null);

  /// Các truyện đang chờ tới lượt tải (không gồm truyện đang tải). Mang cả id
  /// để UI huỷ đúng một mục, không chỉ là tên hiển thị.
  final ValueNotifier<List<EpubPendingJob>> pending = ValueNotifier(const []);

  MeTruyenApi? _api;
  Prefs? _prefs;

  final List<EpubJob> _queue = [];
  final Set<String> _queued = {}; // [EpubJob.key] trong hàng đợi/đang chạy
  bool _running = false;

  /// Truyện đang được xử lý (nằm ngoài [_queue]) — để biết mục nào đang chạy
  /// khi huỷ đơn lẻ.
  EpubJob? _current;

  /// Facade tạm cho nguồn không phải nguồn đang chọn — dựng lúc tải, giải
  /// phóng ngay sau công việc, để "tự tải" chạy bất kể nguồn nào đang chọn.
  final Map<String, MeTruyenApi> _tempApis = {};
  int _gen = 0; // tăng để huỷ mọi việc đang chạy (đổi nguồn / tắt tính năng)

  // Không có WiFi -> để trong hàng đợi, tự chạy lại khi WiFi có.
  final WifiWatcher _wifi = WifiWatcher();

  void configure({required MeTruyenApi api, required Prefs prefs}) {
    _api = api;
    _prefs = prefs;
    _wifi.start(() {
      if (_queue.isNotEmpty) _process();
    });
  }

  /// Gọi khi bắt đầu đọc một truyện. Chỉ chạy nếu người dùng đã bật tính năng.
  void onRead(String sourceId, Story book) {
    if (!(_prefs?.epubSettings.enabled ?? false)) return;
    _enqueue(EpubJob(book: book, sourceId: sourceId));
  }

  /// Tải tiếp một truyện đã tải dở (từ tab Tải xuống, hoặc lượt tự tải lúc mở
  /// app). Chạy bất kể bật/tắt tự tải — cờ đó chỉ chặn việc tự xếp hàng; truyện
  /// thuộc nguồn nào thì tải bằng đúng nguồn đó, không cần đổi nguồn trên app.
  void resume(DownloadedBook book) =>
      _enqueue(EpubJob(book: book.toStory(), sourceId: book.source));

  /// Tải thủ công "N chương từ chương đang đọc" — hành động tường minh của
  /// người dùng, nên **không** kẹt "chờ WiFi": đường tự tải mới chỉ chạy qua
  /// WiFi (không tốn 4G), còn gang tay bấm tải là người dùng đã biết mình đang
  /// ở đâu. Trả `false` nếu truyện này đã trong hàng đợi/đang tải (không xếp lại).
  bool downloadChapters({
    required String sourceId,
    required Story book,
    required int fromIndex,
    required int count,
  }) => _enqueue(
    EpubJob(
      book: book,
      sourceId: sourceId,
      fromIndex: fromIndex,
      count: count,
      wifiRequired: false,
    ),
  );

  bool _enqueue(EpubJob job) {
    if (job.book.id.isEmpty) return false;
    if (!_queued.add(job.key)) return false; // đã có trong hàng đợi/đang chạy
    _queue.add(job);
    _syncPending();
    _process();
    return true;
  }

  /// Facade để tải truyện của một nguồn: dùng chung bản đang chọn nếu trùng,
  /// ngược lại dựng bản tạm — không cần đổi nguồn trên app vẫn tải được.
  MeTruyenApi _apiFor(String sourceId) {
    final current = _api;
    if (current != null && current.source.id == sourceId) return current;
    return _tempApis.putIfAbsent(
      sourceId,
      () => MeTruyenApi(
        source: SourceRegistry.byId(sourceId),
        localReadings: _prefs?.localReadings,
      ),
    );
  }

  void _disposeTempApis() {
    for (final api in _tempApis.values) {
      api.dispose();
    }
    _tempApis.clear();
  }

  /// Huỷ một truyện đang chờ/chạy theo [bookId], không đụng các mục khác.
  ///
  /// Nếu đúng truyện đang xử lý thì bump [gen] để in-flight tự dừng sớm qua các
  /// kiểm tra gen (bỏ kết quả cũ, không ghi đè), rồi chạy lại pipeline cho phần
  /// hàng đợi còn lại — không như [cancelAll] làm kẹt toàn bộ.
  void cancel(String bookId) {
    final before = _queue.length;
    _queue.removeWhere((j) => j.book.id == bookId);
    final removedWaiting = _queue.length < before;
    _queued.removeWhere((k) => k.endsWith(':$bookId'));
    final isActive = _current?.book.id == bookId;
    if (removedWaiting || isActive) {
      _gen++;
      _running = false;
    }
    _syncPending();
    _process();
  }

  /// Dừng và xoá hàng đợi (tắt tính năng). Không còn huỷ khi đổi nguồn — "tự
  /// tải" phải chạy tiếp bất kể nguồn nào đang được chọn.
  void cancelAll() {
    _gen++;
    _queue.clear();
    _queued.clear();
    _running = false;
    status.value = null;
    _disposeTempApis();
    _syncPending();
  }

  void _syncPending() => pending.value = [
    for (final j in _queue)
      EpubPendingJob(bookId: j.book.id, title: j.book.name),
  ];

  void _emitWaiting() {
    if (_queue.isEmpty) return;
    status.value = EpubJobStatus.of(
      _queue.first.book,
      EpubPhase.waitingWifi,
      message: 'Chờ WiFi để tải',
    );
  }

  Future<void> _process() async {
    if (_running) return;
    _running = true;
    final gen = _gen;
    try {
      while (_queue.isNotEmpty && gen == _gen) {
        // Chỉ đường tự tải ([wifiRequired]) phải chờ WiFi. Lượt tải thủ công
        // ("Tải N chương") không kẹt — người dùng tường minh yêu cầu, tải qua
        // mạng di động là chuyện họ đã chấp nhận.
        final next = _queue.first;
        if (next.wifiRequired && !_wifi.hasWifi) {
          _emitWaiting(); // giữ nguyên hàng đợi; listener WiFi sẽ gọi lại
          return;
        }
        final job = _queue.removeAt(0);
        _current = job;
        _syncPending();
        EpubBookResult result;
        try {
          result = await _download(job, gen);
        } catch (e) {
          status.value = EpubJobStatus.of(
            job.book,
            EpubPhase.error,
            message: '$e',
          );
          result = EpubBookResult.error;
        }
        _current = null;
        if (gen != _gen) return; // đã bị huỷ
        if (result == EpubBookResult.pausedNoWifi) {
          _queue.insert(0, job); // trả lại đầu hàng đợi, chờ WiFi
          _syncPending();
          _emitWaiting();
          return;
        }
        _queued.remove(job.key); // done / error
        _syncPending();
      }
    } finally {
      _current = null;
      if (gen == _gen) _running = false;
    }
  }

  Future<EpubBookResult> _download(EpubJob job, int gen) async {
    if (job.wifiRequired && !_wifi.hasWifi) return EpubBookResult.pausedNoWifi;
    final api = _apiFor(job.sourceId);
    try {
      return await EpubBookDownloader(
        api: api,
        dir: Directory(_prefs!.epubSettings.path),
        isCancelled: () => gen != _gen,
        // Lượt tải thủ công không bị dừng vì mất WiFi — để downloader cứ tải
        // tới khi API thực sự báo lỗi (người dùng sẽ thấy error và "Tải tiếp").
        hasWifi: () => job.wifiRequired ? _wifi.hasWifi : true,
        onStatus: (s) => status.value = s,
      ).run(job);
    } finally {
      if (!identical(api, _api)) {
        _tempApis.remove(job.sourceId);
        api.dispose();
      }
    }
  }
}
