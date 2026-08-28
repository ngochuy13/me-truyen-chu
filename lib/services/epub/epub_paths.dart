import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

/// Thư mục lưu EPUB mặc định — giải theo nền tảng lúc chạy, vì đường dẫn tuyệt
/// đối kiểu máy Mac không tồn tại (và không ghi được) trên iPhone.
///
/// - macOS: thư mục `books` trong dự án (máy dev, tiện xem bằng Finder).
/// - iOS/khác: thư mục Documents trong sandbox của app. Lấy KHÔNG cần plugin
///   path_provider (đang lỗi link): thư mục tạm của app là `<container>/tmp`,
///   nên Documents là `<container>/Documents`.
class EpubPaths {
  EpubPaths._();

  static const String _macDefault =
      '/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/books';

  static String _default = _macDefault;

  /// Đường dẫn mặc định đã giải. Gọi [init] một lần lúc mở app trước khi dùng.
  static String get defaultDir => _default;

  static void init() {
    // Web không có filesystem cục bộ; tránh Platform.* (crash khi chạy web).
    if (kIsWeb) return;
    if (Platform.isMacOS) {
      _default = _macDefault;
      return;
    }
    final docs = _appDocumentsDir();
    if (docs != null && docs.isNotEmpty) {
      _default = '$docs${Platform.pathSeparator}books';
    }
  }

  /// Thư mục Documents của app (iOS) không cần path_provider.
  static String? _appDocumentsDir() {
    final sep = Platform.pathSeparator;
    // `<container>/tmp` -> `<container>/Documents`.
    try {
      final container = Directory.systemTemp.parent.path;
      if (container.isNotEmpty) return '$container${sep}Documents';
    } catch (_) {}
    // Dự phòng: biến môi trường HOME (một số nền tảng có).
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) return '$home${sep}Documents';
    return null;
  }
}
