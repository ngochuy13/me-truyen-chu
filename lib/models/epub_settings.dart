import '../services/epub/epub_paths.dart';

/// Cấu hình tính năng tự tải truyện đang đọc ra file EPUB.
class EpubSettings {
  /// Bật thì mỗi lần mở đọc một truyện sẽ tự tải các chương còn thiếu về epub.
  final bool enabled;

  /// Thư mục chứa các file `.epub`.
  final String path;

  const EpubSettings({required this.enabled, required this.path});

  static const bool defaultEnabled = false;

  /// Thư mục mặc định — giải theo nền tảng (xem [EpubPaths]).
  static String get defaultPath => EpubPaths.defaultDir;

  static EpubSettings get initial =>
      EpubSettings(enabled: defaultEnabled, path: defaultPath);

  EpubSettings copyWith({bool? enabled, String? path}) {
    final next = (path ?? this.path).trim();
    return EpubSettings(
      enabled: enabled ?? this.enabled,
      path: next.isEmpty ? defaultPath : next,
    );
  }
}
