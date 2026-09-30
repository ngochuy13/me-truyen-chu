import 'package:flutter/foundation.dart';

import '../aggregate/source_api_pool.dart';
import '../metruyen_api.dart';
import '../prefs.dart';
import 'epub_download_service.dart';
import 'epub_library.dart';

/// Lượt tự tải lúc mở app: tải nốt truyện đang dở + tải chương mới ra của
/// truyện đã đủ. Chỉ chạy khi người dùng bật "Tự tải EPUB".
///
/// Tách hai nhịp:
/// - Truyện còn chương chưa tải -> xếp hàng ngay mỗi lần mở app.
/// - Truyện đã đủ -> hỏi nguồn số chương mới nhất, **tối đa mỗi
///   [updateInterval] một lần**. iOS cold-start liên tục; mỗi lần mở mà hỏi lại
///   hàng chục truyện là tự rước giới hạn tần suất của máy chủ.
class EpubAutoResume {
  EpubAutoResume({required Prefs prefs, required SourceApiPool pool})
    : this.custom(
        prefs: prefs,
        latestIndexOf: (b) async =>
            (await pool
                    .forSource(SourceRegistry.byId(b.source))
                    .fetchStoryDetail(b.bookId))
                .latestIndex,
        enqueue: EpubDownloadService.instance.resume,
        scan: scanEpubLibrary,
      );

  @visibleForTesting
  EpubAutoResume.custom({
    required this.prefs,
    required this.latestIndexOf,
    required this.enqueue,
    required this.scan,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const Duration updateInterval = Duration(hours: 6);

  final Prefs prefs;

  /// Số chương mới nhất nguồn báo cho truyện; ném lỗi nếu không hỏi được.
  final Future<int> Function(DownloadedBook) latestIndexOf;

  /// Xếp một truyện vào hàng đợi tải.
  final void Function(DownloadedBook) enqueue;

  /// Liệt kê truyện đã tải trong thư mục.
  final Future<List<DownloadedBook>> Function(String path) scan;
  final DateTime Function() _now;

  Future<void> run() async {
    final settings = prefs.epubSettings;
    if (!settings.enabled) return;
    // Bỏ truyện của nguồn đã gỡ: service lùi id lạ về nguồn mặc định, tải
    // nhầm sang site khác.
    final books = [
      for (final b in await scan(settings.path))
        if (SourceRegistry.find(b.source) != null) b,
    ];
    // Truyện dở trước: người dùng đang chờ chúng, dò chương mới chỉ là phòng hờ.
    books.where((b) => b.hasPending).forEach(enqueue);
    if (!_updateCheckDue()) return;
    await _checkForNewChapters(books.where((b) => !b.hasPending));
  }

  bool _updateCheckDue() {
    final last = prefs.epubUpdateCheckedAt;
    return last == null || _now().difference(last) >= updateInterval;
  }

  /// Tuần tự từng truyện (không dồn cả loạt lên máy chủ cùng lúc). Chỉ ghi mốc
  /// đã dò khi có ít nhất một truyện hỏi được — mất mạng cả lượt thì lần mở
  /// sau dò lại, không bị hoãn oan [updateInterval].
  Future<void> _checkForNewChapters(Iterable<DownloadedBook> books) async {
    var reached = false;
    for (final b in books) {
      if (!prefs.epubSettings.enabled) return; // người dùng vừa tắt
      final hasNew = await _hasNewChapters(b);
      if (hasNew == null) continue;
      reached = true;
      if (hasNew) enqueue(b);
    }
    if (reached) await prefs.saveEpubUpdateCheckedAt(_now());
  }

  /// `null` = không hỏi được (mạng/nguồn lỗi).
  Future<bool?> _hasNewChapters(DownloadedBook b) async {
    try {
      final latest = await latestIndexOf(b);
      // Nguồn không báo số chương mới nhất -> để service liệt kê lại cho chắc;
      // không có gì mới thì service bỏ qua, không ghi lại file.
      return latest <= 0 || latest > b.lastIndex;
    } catch (_) {
      return null;
    }
  }
}
