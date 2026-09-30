import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/chapter.dart';
import '../metruyen_api.dart';
import 'epub_builder.dart';
import 'epub_manifest.dart';

/// Lấy danh sách chương + nội dung chương của một truyện qua [api], trong một
/// lượt tải. Giữ bộ đếm lỗi của lượt đó nên mỗi truyện dựng một bản mới.
class EpubChapterFetcher {
  EpubChapterFetcher({required this.api, required this.isCancelled});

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

  final MeTruyenApi api;

  /// `true` khi lượt tải đã bị huỷ (đổi/tắt/huỷ đơn lẻ) -> dừng sớm.
  final bool Function() isCancelled;

  int _consecFails = 0;
  final Map<int, int> _fails = {};

  /// Mọi chương của [bookId], đi hết các trang tới khi nguồn trả rỗng/lặp.
  Future<List<Chapter>> fetchAll(String bookId) async {
    final all = <Chapter>[];
    final seen = <String>{};
    for (var page = 1; page <= _pageCap; page++) {
      if (isCancelled()) break;
      final list = await api.fetchChapters(bookId, page: page);
      if (list.isEmpty) break;
      final fresh = list.where((c) => seen.add(c.id)).toList();
      if (fresh.isEmpty) break; // API lặp lại trang đầu khi hết chương
      all.addAll(fresh);
    }
    return all;
  }

  /// Tải nội dung một loạt chương (tuần tự + nghỉ nhẹ cho đỡ bị chặn tần suất).
  /// Một chương lỗi KHÔNG làm dừng cả truyện: lỗi vài lần thì bỏ qua chương đó;
  /// lỗi liên tiếp quá nhiều (tường VIP/mất mạng) thì trả `true` để dừng.
  Future<bool> downloadBatch(
    List<EpubChapterEntry> batch,
    Map<int, String> bodies,
  ) async {
    for (final ch in batch) {
      if (isCancelled()) return false;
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

  /// Ảnh bìa từ [url]; `null` nếu không có hoặc tải lỗi.
  static Future<Uint8List?> fetchCover(String? url) async {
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
}
