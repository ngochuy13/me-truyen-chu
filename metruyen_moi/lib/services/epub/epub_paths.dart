import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Thư mục lưu EPUB mặc định — giải theo nền tảng lúc chạy, vì đường dẫn tuyệt
/// đối kiểu máy Mac không tồn tại (và không ghi được) trên iPhone.
///
/// - macOS: thư mục `books` trong dự án (máy dev, tiện xem bằng Finder).
/// - iOS/khác: thư mục Documents của app (ghi được, hiện trong app Files nếu
///   bật chia sẻ file) — user không cần tự biết đường dẫn.
class EpubPaths {
  EpubPaths._();

  static const String _macDefault =
      '/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/books';

  static String _default = _macDefault;

  /// Đường dẫn mặc định đã giải. Gọi [init] một lần lúc mở app trước khi dùng.
  static String get defaultDir => _default;

  static Future<void> init() async {
    try {
      if (Platform.isMacOS) {
        _default = _macDefault;
        return;
      }
      final docs = await getApplicationDocumentsDirectory();
      _default = '${docs.path}${Platform.pathSeparator}books';
    } catch (_) {
      // Giữ mặc định cũ nếu không lấy được (không để chặn khởi động app).
    }
  }
}
