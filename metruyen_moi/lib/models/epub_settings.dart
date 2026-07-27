/// Cấu hình tính năng tự tải truyện đang đọc ra file EPUB.
class EpubSettings {
  /// Bật thì mỗi lần mở đọc một truyện sẽ tự tải các chương còn thiếu về epub.
  final bool enabled;

  /// Thư mục chứa các file `.epub`.
  final String path;

  const EpubSettings({required this.enabled, required this.path});

  /// Thư mục mặc định — máy dev của người dùng.
  static const String defaultPath =
      '/Users/macbook/WorkPlace/Hackathon/me-truyen-chu/books';

  static const EpubSettings initial = EpubSettings(
    enabled: false,
    path: defaultPath,
  );

  EpubSettings copyWith({bool? enabled, String? path}) => EpubSettings(
    enabled: enabled ?? this.enabled,
    path: (path ?? this.path).trim().isEmpty ? defaultPath : (path ?? this.path),
  );
}
