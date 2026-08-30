import 'dart:convert';

import 'json.dart';
import 'prefs.dart';
import 'source/source_registry.dart';

/// Sao lưu / khôi phục dữ liệu đọc bằng **một file JSON**.
///
/// Đây là đường đồng bộ không cần máy chủ: xuất ở máy này, bưng file qua bất kỳ
/// đâu (Zalo, Drive, USB), nhập ở máy kia. Nhập là **trộn** chứ không đè — mỗi
/// truyện giữ bản đọc xa nhất theo dấu thời gian — nên nhập qua nhập lại, hay
/// nhập chéo hai chiều, đều không mất tiến độ.
///
/// Cố ý **không nén**: cả kho chỉ vài trăm KB, để JSON thô thì mở bằng Notepad
/// là đọc/sửa/soi được — đúng cái mình cần khi file sao lưu có vấn đề.
///
/// Nội dung gói theo:
/// - `readings`  — tủ "Đang đọc" của mọi nguồn (kèm bìa, tên -> khỏi gọi mạng)
/// - `progress`  — chỗ đọc dở từng chương, gom theo `NovelSource.id`
/// - `settings`  — cỡ chữ, nền, font, bộ lọc, lịch sử tìm, nguồn đang chọn,
///   danh sách nguồn đã giấu (phần duy nhất trong `settings` được **trộn** kể
///   cả khi không phục hồi cài đặt — xem [import])
///
/// Cố ý **bỏ ra ngoài**: token đăng nhập (xem [Prefs.exportSettings]) và file
/// `.epub` đã tải (nặng, tải lại được).
class BackupService {
  BackupService(this._prefs);

  final Prefs _prefs;

  /// Dấu nhận dạng file — nhập nhầm file JSON của app khác thì báo ngay.
  static const appTag = 'metruyen_moi.backup';

  /// Số hiệu định dạng. Tăng khi hình dạng dữ liệu đổi kiểu không đọc ngược
  /// được; app từ chối file có số hiệu **lớn hơn** số nó biết.
  static const formatVersion = 1;

  /// Tên file gợi ý, có ngày để nhiều bản sao lưu không đè nhau.
  static String fileNameFor(DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'metruyen-backup-'
        '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}.json';
  }

  // ---------------- Xuất ----------------

  /// Gói toàn bộ dữ liệu đọc + tuỳ chọn thành map JSON.
  Map<String, dynamic> export() {
    final progress = <String, dynamic>{};
    for (final source in SourceRegistry.all) {
      final table = _prefs.progress.exportTable(source);
      if (table.isNotEmpty) progress[source.id] = table;
    }
    return {
      'app': appTag,
      'version': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'readings': _prefs.localReadings.exportRaw(),
      'progress': progress,
      'settings': _prefs.exportSettings(),
    };
  }

  /// Nội dung file sao lưu (JSON thụt lề 2 — người đọc được).
  String exportJson() => const JsonEncoder.withIndent('  ').convert(export());

  // ---------------- Nhập ----------------

  /// Giải mã + kiểm tra nội dung file. Ném [BackupFormatException] với lời giải
  /// thích bằng tiếng Việt nếu file không dùng được — nơi gọi hiện thẳng ra
  /// snackbar, khỏi phải tự đoán lỗi.
  static Map<String, dynamic> decode(String text) {
    final Object? parsed;
    try {
      parsed = jsonDecode(text);
    } on FormatException {
      throw const BackupFormatException('File không phải JSON hợp lệ.');
    }
    if (parsed is! Map) {
      throw const BackupFormatException('File sao lưu sai cấu trúc.');
    }
    final data = JsonMap.from(parsed);
    if (Json.text(data['app']) != appTag) {
      throw const BackupFormatException(
        'Đây không phải file sao lưu của app này.',
      );
    }
    final version = Json.integer(data['version']);
    if (version > formatVersion) {
      throw BackupFormatException(
        'File tạo bởi bản app mới hơn (định dạng v$version). '
        'Cập nhật app rồi nhập lại.',
      );
    }
    return data;
  }

  /// Trộn [data] vào dữ liệu của máy này.
  ///
  /// Tủ truyện và chỗ đọc dở luôn được trộn (an toàn — chỉ tiến, không lùi).
  /// Tuỳ chọn thì phải xin phép qua [restoreSettings] vì nó **đè**: cỡ chữ hợp
  /// máy này chưa chắc hợp máy kia.
  Future<BackupReport> import(
    Map<String, dynamic> data, {
    bool restoreSettings = false,
  }) async {
    var readings = 0;
    final rawReadings = data['readings'];
    if (rawReadings is List) {
      readings = await _prefs.localReadings.mergeRaw(
        rawReadings.whereType<Map>().map(JsonMap.from).toList(),
      );
    }

    var chapters = 0;
    var skippedSources = 0;
    final rawProgress = data['progress'];
    if (rawProgress is Map) {
      for (final entry in rawProgress.entries) {
        final source = SourceRegistry.find(entry.key.toString());
        if (source == null) {
          skippedSources++; // nguồn đã bị gỡ khỏi app -> bỏ, đừng đoán bừa
          continue;
        }
        if (entry.value is! Map) continue;
        chapters += await _prefs.progress.mergeTable(
          source,
          JsonMap.from(entry.value as Map),
        );
      }
    }

    var settingsRestored = false;
    var hiddenSources = 0;
    final rawSettings = data['settings'];
    if (restoreSettings && rawSettings is Map) {
      await _prefs.restoreSettings(JsonMap.from(rawSettings));
      settingsRestored = true;
    } else if (rawSettings is Map) {
      // Nguồn đã giấu đi cả đường đồng bộ, không chờ ai bấm "phục hồi cài đặt":
      // site chết là chết ở mọi máy, còn cỡ chữ hay nền thì mỗi máy một khác.
      // Trộn theo dấu thời gian từng nguồn nên bỏ giấu ở máy này không bị máy
      // kia giấu lại ở vòng sau.
      hiddenSources = await _prefs.mergeHiddenSources(
        JsonMap.from(rawSettings),
      );
    }

    return BackupReport(
      readings: readings,
      chapters: chapters,
      skippedSources: skippedSources,
      settingsRestored: settingsRestored,
      hiddenSources: hiddenSources,
    );
  }
}

/// Kết quả một lượt nhập — để báo cho người dùng đúng cái đã đổi.
class BackupReport {
  /// Số truyện trong tủ "Đang đọc" được thêm hoặc đẩy tiến độ lên.
  final int readings;

  /// Số chương được cập nhật chỗ đọc dở.
  final int chapters;

  /// Số nguồn trong file mà app này không còn hỗ trợ (đã bỏ qua).
  final int skippedSources;

  final bool settingsRestored;

  /// Số nguồn được giấu / hiện lại theo bản của máy kia.
  final int hiddenSources;

  const BackupReport({
    required this.readings,
    required this.chapters,
    required this.skippedSources,
    required this.settingsRestored,
    this.hiddenSources = 0,
  });

  bool get isEmpty =>
      readings == 0 && chapters == 0 && hiddenSources == 0 && !settingsRestored;

  /// Câu tóm tắt hiện lên snackbar sau khi nhập.
  String get summary {
    if (isEmpty) {
      return 'Không có gì mới — máy này đã đọc xa hơn hoặc bằng file.';
    }
    final parts = <String>[
      if (readings > 0) '$readings truyện',
      if (chapters > 0) '$chapters chương',
      if (hiddenSources > 0) '$hiddenSources nguồn đã ẩn',
      if (settingsRestored) 'cài đặt',
    ];
    final tail = skippedSources > 0
        ? ' (bỏ qua $skippedSources nguồn app không còn hỗ trợ)'
        : '';
    return 'Đã nhập ${parts.join(', ')}.$tail';
  }
}

/// File sao lưu không dùng được — [message] đã là tiếng Việt cho người dùng.
class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);
  @override
  String toString() => message;
}
