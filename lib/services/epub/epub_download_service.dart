import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/chapter.dart';
import '../../models/story.dart';
import '../metruyen_api.dart';
import '../prefs.dart';
import 'epub_builder.dart';
import 'epub_manifest.dart';
import 'epub_store.dart';

enum EpubPhase { listing, downloading, done, error, waitingWifi }

/// Kết quả một lượt tải một truyện.
enum _BookResult { done, error, pausedNoWifi }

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

/// Một truyện đang chờ tới lượt trong hàng đợi (chưa gồm truyện đang xử lý).
class EpubPendingJob {
  final String bookId;
  final String title;
  const EpubPendingJob({required this.bookId, required this.title});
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

  /// Một chương lỗi mạng bao nhiêu lần trong một lượt thì bỏ qua (coi như khoá)
  /// để khỏi kẹt cả truyện vì một chương xấu.
  static const int _maxChapterTries = 3;

  /// Lỗi mạng liên tiếp bấy nhiêu chương thì coi là "tường" (chương VIP hoặc
  /// mất mạng) -> dừng, để dành tải tiếp lần sau.
  static const int _wallThreshold = 8;

  /// Nghỉ nhẹ giữa các chương tải thành công cho đỡ bị chặn tần suất.
  static const Duration _throttle = Duration(milliseconds: 40);
  static const Duration _failBackoff = Duration(seconds: 1);

  final EpubStore _store = const EpubStore();

  // Trạng thái trong một lượt tải một truyện (chỉ 1 truyện chạy mỗi lúc).
  int _consecFails = 0;
  final Map<int, int> _fails = {};

  /// Trạng thái công việc hiện tại (null = rảnh).
  final ValueNotifier<EpubJobStatus?> status = ValueNotifier(null);

  /// Các truyện đang chờ tới lượt tải (không gồm truyện đang tải). Mang cả id
  /// để UI huỷ đúng một mục, không chỉ là tên hiển thị.
  final ValueNotifier<List<EpubPendingJob>> pending = ValueNotifier(const []);

  MeTruyenApi? _api;
  Prefs? _prefs;

  final List<_Job> _queue = [];
  final Set<String> _queued =
      {}; // '<source>:<bookId>' trong hàng đợi/đang chạy
  bool _running = false;

  /// Truyện đang được xử lý (nằm ngoài [_queue]) — để biết mục nào đang chạy
  /// khi huỷ đơn lẻ.
  _Job? _current;

  /// Facade tạm cho nguồn không phải nguồn đang chọn — dựng lúc tải, giải
  /// phóng ngay sau công việc, để "tự tải" chạy bất kể nguồn nào đang chọn.
  final Map<String, MeTruyenApi> _tempApis = {};
  int _gen = 0; // tăng để huỷ mọi việc đang chạy (đổi nguồn / tắt tính năng)

  // Chỉ tải qua WiFi/Ethernet (tránh tốn 4G). Không có -> để trong hàng đợi,
  // tự chạy lại khi WiFi có.
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _wifi = true; // giả định có tới khi kiểm tra xong

  void configure({required MeTruyenApi api, required Prefs prefs}) {
    _api = api;
    _prefs = prefs;
    // Nếu plugin connectivity thiếu/lỗi (MissingPluginException...), coi như có
    // mạng (_wifi = true) để không chặn tải, và nuốt lỗi cho khỏi spam.
    _connSub ??= _connectivity.onConnectivityChanged.listen(
      _onConnectivity,
      onError: (_) => _wifi = true,
    );
    _connectivity.checkConnectivity().then(_onConnectivity).catchError((_) {});
  }

  bool get _hasWifi => _wifi;

  void _onConnectivity(List<ConnectivityResult> results) {
    final wifi =
        results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
    final regained = wifi && !_wifi;
    _wifi = wifi;
    // Vừa có WiFi lại -> tiếp tục hàng đợi đang chờ.
    if (regained && _queue.isNotEmpty) _process();
  }

  /// Gọi khi bắt đầu đọc một truyện. Chỉ chạy nếu người dùng đã bật tính năng.
  void onRead(String sourceId, Story book) {
    if (!(_prefs?.epubSettings.enabled ?? false)) return;
    _enqueue(sourceId, book);
  }

  /// Tải tiếp một truyện đã tải dở (từ tab Tải xuống). Chạy bất kể bật/tắt tự
  /// tải; truyện thuộc nguồn nào thì tải bằng đúng nguồn đó, không cần đổi
  /// nguồn trên app.
  bool resume({
    required String bookId,
    required String title,
    required String author,
    String? coverUrl,
    required String source,
  }) {
    _enqueue(
      source,
      Story(
        id: bookId,
        name: title,
        slug: '',
        synopsis: '',
        author: author,
        statusName: '',
        latestIndex: 0,
        poster: Poster(url: coverUrl),
      ),
    );
    return true;
  }

  void _enqueue(String sourceId, Story book) {
    if (book.id.isEmpty) return;
    final key = '$sourceId:${book.id}';
    if (!_queued.add(key)) return; // đã có trong hàng đợi/đang chạy
    _queue.add(_Job(book: book, sourceId: sourceId));
    _syncPending();
    _process();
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
    final b = _queue.first.book;
    status.value = EpubJobStatus(
      bookId: b.id,
      title: b.name,
      done: 0,
      total: 0,
      phase: EpubPhase.waitingWifi,
      message: 'Chờ WiFi để tải',
    );
  }

  Future<void> _process() async {
    if (_running) return;
    _running = true;
    final gen = _gen;
    try {
      while (_queue.isNotEmpty && gen == _gen) {
        if (!_hasWifi) {
          _emitWaiting(); // giữ nguyên hàng đợi; listener WiFi sẽ gọi lại
          return;
        }
        final job = _queue.removeAt(0);
        _current = job;
        _syncPending();
        _BookResult result;
        try {
          result = await _downloadBook(job, gen);
        } catch (e) {
          _emit(job.book, EpubPhase.error, message: '$e');
          result = _BookResult.error;
        }
        _current = null;
        if (gen != _gen) return; // đã bị huỷ
        if (result == _BookResult.pausedNoWifi) {
          _queue.insert(0, job); // trả lại đầu hàng đợi, chờ WiFi
          _syncPending();
          _emitWaiting();
          return;
        }
        _queued.remove('${job.sourceId}:${job.book.id}'); // done / error
        _syncPending();
      }
    } finally {
      _current = null;
      if (gen == _gen) _running = false;
    }
  }

  Future<_BookResult> _downloadBook(_Job job, int gen) async {
    if (!_hasWifi) return _BookResult.pausedNoWifi;
    final api = _apiFor(job.sourceId);
    final isTemp = !identical(api, _api);
    try {
      final settings = _prefs!.epubSettings;
      if (!settings.enabled) return _BookResult.done;
      final book = job.book;
      final sourceId = job.sourceId;
      final file = _store.epubFile(
        Directory(settings.path),
        book.name,
        book.id,
      );

      // Load epub cũ: inflate toàn bộ zip + decode từng chương xhtml là CPU nặng —
      // chạy isolate như đường mở ebook (reader_page) để không đơ UI khi nối tải.
      // `const EpubStore()` dựng ngay trong closure, KHÔNG dùng field `_store`:
      // chạm vào field là bắt `this` (service giữ http.Client + subscription
      // connectivity) -> Isolate.run ném "object is unsendable".
      final loaded = await Isolate.run(() => const EpubStore().load(file));
      final manifest = loaded?.manifest ?? EpubManifest.fresh(sourceId, book);
      final bodies = loaded?.chapters ?? <int, String>{};
      Uint8List? cover = loaded?.coverBytes;
      final coverMime = (manifest.coverUrl ?? '').toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      _emit(book, EpubPhase.listing, m: manifest);

      // Làm mới danh sách chương (bắt cả chương vừa ra) rồi gộp vào sổ.
      try {
        final all = await _fetchAllChapters(api, book.id, gen);
        if (all.isNotEmpty) manifest.mergeChapters(all);
      } on ApiException {
        // Mất mạng lúc liệt kê -> tải tiếp theo sổ đã có (nếu có).
      }
      if (_stale(gen)) return _BookResult.done;

      if (!manifest.hasPending) {
        await _rebuild(file, manifest, bodies, cover, coverMime);
        _emit(book, EpubPhase.done, m: manifest);
        return _BookResult.done;
      }

      cover ??= await _tryFetchCover(manifest.coverUrl);
      _consecFails = 0;
      _fails.clear();

      while (!_stale(gen)) {
        final batch = manifest.pending.take(batchSize).toList();
        if (batch.isEmpty) break;
        _emit(book, EpubPhase.downloading, m: manifest);
        final wall = await _downloadBatch(api, batch, bodies, gen);
        await _rebuild(file, manifest, bodies, cover, coverMime);
        if (wall) {
          // Mất WiFi -> tạm dừng, giữ trong hàng đợi để tự tải tiếp khi có WiFi.
          if (!_hasWifi) return _BookResult.pausedNoWifi;
          _emit(
            book,
            EpubPhase.error,
            m: manifest,
            message:
                'Tạm dừng ở chương ${batch.first.index} (máy chủ giới hạn '
                'tần suất). Bấm Tải tiếp / mở đọc lại để tải nốt.',
          );
          return _BookResult.error;
        }
      }
      if (!_stale(gen)) _emit(book, EpubPhase.done, m: manifest);
      return _BookResult.done;
    } finally {
      if (isTemp) {
        _tempApis.remove(job.sourceId);
        api.dispose();
      }
    }
  }

  /// Tải nội dung một loạt chương (tuần tự + nghỉ nhẹ cho đỡ bị chặn tần suất).
  /// Một chương lỗi KHÔNG làm dừng cả truyện: lỗi vài lần thì bỏ qua chương đó;
  /// lỗi liên tiếp quá nhiều (tường VIP/mất mạng) thì trả `true` để dừng.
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
          _consecFails = 0;
          continue;
        }
        bodies[ch.index] = EpubBuilder.chapterXhtml(
          title: content.name.isNotEmpty
              ? content.name
              : (ch.name.isEmpty ? 'Chương ${ch.index}' : ch.name),
          paragraphs: content.paragraphs,
        );
        if (content.name.isNotEmpty) ch.name = content.name;
        ch.downloaded = true;
        _consecFails = 0;
        await Future.delayed(_throttle);
      } on ApiException {
        _consecFails++;
        final tries = (_fails[ch.index] ?? 0) + 1;
        _fails[ch.index] = tries;
        // Chương cứ lỗi mãi -> bỏ qua để phần còn lại tải được.
        if (tries >= _maxChapterTries) ch.locked = true;
        if (_consecFails >= _wallThreshold) return true; // gặp tường
        // Backoff tăng dần: cho máy chủ nghỉ nếu đang giới hạn tần suất.
        await Future.delayed(_failBackoff * _consecFails);
      } catch (_) {
        // Lỗi không phải mạng (giải mã/parse) -> chương hỏng, bỏ qua hẳn.
        ch.locked = true;
        _consecFails = 0;
      }
    }
    return false;
  }

  Future<List<Chapter>> _fetchAllChapters(
    MeTruyenApi api,
    String bookId,
    int gen,
  ) async {
    final all = <Chapter>[];
    final seen = <String>{};
    for (var page = 1; page <= _pageCap; page++) {
      if (gen != _gen) break;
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
    // Zip-encode toàn bộ epub là thao tác CPU nặng — chạy trong isolate để
    // không làm giật frame trong lúc đang cuộn/xem màn hình tải xuống.
    // EpubManifest/EpubBuilder là lớp thuần Dart (không nắm tài nguyên hệ
    // thống) nên isolate copy được nguyên vẹn.
    final bytes = await Isolate.run(
      () => EpubBuilder.build(
        manifest: manifest,
        chapters: bodies,
        coverBytes: cover,
        coverMime: coverMime,
        modified: DateTime.now(),
      ),
    );
    await _store.write(file, bytes);
  }

  bool _stale(int gen) => gen != _gen;

  void _emit(Story book, EpubPhase phase, {EpubManifest? m, String? message}) {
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

/// Một truyện chờ tải trong hàng đợi, kèm nguồn thuộc về — để tải được bất kể
/// nguồn nào đang được chọn trên app.
class _Job {
  final Story book;
  final String sourceId;
  const _Job({required this.book, required this.sourceId});
}
