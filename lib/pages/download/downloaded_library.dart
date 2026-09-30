import 'package:flutter/foundation.dart';

import '../../services/epub/epub_download_service.dart';
import '../../services/epub/epub_library.dart';

/// Danh sách truyện đã tải trong thư mục [pathOf] cho màn Cài đặt. Tự quét lại
/// mỗi khi service báo tải xong một truyện.
class DownloadedLibrary extends ChangeNotifier {
  DownloadedLibrary({required this.pathOf}) {
    _service.status.addListener(_onStatus);
    reload();
  }

  /// Thư mục lưu hiện tại — đọc lúc quét vì người dùng đổi được giữa chừng.
  final String Function() pathOf;

  final _service = EpubDownloadService.instance;

  List<DownloadedBook> _books = const [];
  bool _loading = true;
  bool _disposed = false;
  Future<void>? _scanFuture;

  List<DownloadedBook> get books => _books;
  bool get loading => _loading;

  void _onStatus() {
    if (_service.status.value?.phase == EpubPhase.done) reload();
  }

  /// In-flight guard: nếu một lượt quét thư mục đang chạy thì tái dùng future
  /// đó thay vì chạy song song (tốn tài nguyên + kết quả cũ dễ đè bản mới).
  Future<void> reload() {
    final inFlight = _scanFuture;
    if (inFlight != null) return inFlight;
    return _scanFuture = _scan().whenComplete(() => _scanFuture = null);
  }

  Future<void> _scan() async {
    _set(loading: true);
    try {
      _set(books: await scanEpubLibrary(pathOf()), loading: false);
    } catch (e) {
      // Quét thư mục hỏng (quyền, path rác, epub lỗi) không được để cờ loading
      // treo vĩnh viễn — _onStatus gọi lại hàm này mỗi lần tải xong một truyện.
      _set(loading: false);
      debugPrint('Quét thư mục tải xuống thất bại: $e');
    }
  }

  void _set({List<DownloadedBook>? books, required bool loading}) {
    if (_disposed) return;
    _books = books ?? _books;
    _loading = loading;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _service.status.removeListener(_onStatus);
    super.dispose();
  }
}
