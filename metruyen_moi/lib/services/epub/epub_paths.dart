import 'dart:io';

/// Thư mục lưu EPUB mặc định — giải theo nền tảng lúc chạy, vì đường dẫn tuyệt
/// đối kiểu máy Mac không tồn tại (và không ghi được) trên iPhone.
///
/// - macOS: thư mục `books` trong dự án (máy dev, tiện xem bằng Finder).
/// - iOS/khác: thư mục Documents trong sandbox của app (ghi được, hiện trong
///   app Files nếu bật chia sẻ file). Lấy qua biến môi trường `HOME` — trên iOS
///   nó trỏ tới container của app — nên KHÔNG cần plugin path_provider (plugin
///   này đang lỗi link trên Flutter hiện tại).
class EpubPaths {
  EpubPaths._();

  static const String _macDefault =
      '/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/books';

  static String _default = _macDefault;

  /// Đường dẫn mặc định đã giải. Gọi [init] một lần lúc mở app trước khi dùng.
  static String get defaultDir => _default;

  static void init() {
    if (Platform.isMacOS) {
      _default = _macDefault;
      return;
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      _default = '$home${Platform.pathSeparator}Documents'
          '${Platform.pathSeparator}books';
    }
  }
}
