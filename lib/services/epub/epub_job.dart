import '../../models/story.dart';
import 'epub_manifest.dart';

enum EpubPhase { listing, downloading, done, error, waitingWifi }

/// Kết quả một lượt tải một truyện.
enum EpubBookResult { done, error, pausedNoWifi }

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

  /// Trạng thái của [book], lấy số chương đã tải/tổng từ sổ [m] nếu có. Khi tải
  /// theo cửa sổ ([from]/[count] khác null) thì tính đúng trong dải đó — không
  /// phải toàn bộ sổ.
  factory EpubJobStatus.of(
    Story book,
    EpubPhase phase, {
    EpubManifest? m,
    int? from,
    int? count,
    String? message,
  }) => EpubJobStatus(
    bookId: book.id,
    title: book.name,
    done: m == null
        ? 0
        : (from == null ? m.doneCount : m.doneWithin(from, count)),
    total: m == null
        ? 0
        : (from == null ? m.totalCount : m.totalWithin(from, count)),
    phase: phase,
    message: message,
  );
}

/// Một truyện đang chờ tới lượt trong hàng đợi (chưa gồm truyện đang xử lý).
class EpubPendingJob {
  final String bookId;
  final String title;
  const EpubPendingJob({required this.bookId, required this.title});
}

/// Một truyện chờ tải trong hàng đợi, kèm nguồn thuộc về — để tải được bất kể
/// nguồn nào đang được chọn trên app.
///
/// [fromIndex]/[count] giới hạn lượt tải vào một dải chương (vd "50 chương từ
/// chương đang đọc") — `null` = toàn bộ sổ. [wifiRequired] phân biệt đường tự
/// tải (chỉ chạy qua WiFi) với lượt tải thủ công của người dùng (không kẹt chờ
/// WiFi khi đang di động).
class EpubJob {
  final Story book;
  final String sourceId;
  final int? fromIndex;
  final int? count;
  final bool wifiRequired;

  const EpubJob({
    required this.book,
    required this.sourceId,
    this.fromIndex,
    this.count,
    this.wifiRequired = true,
  });

  /// Khoá chống trùng trong hàng đợi: cùng id ở hai nguồn là hai truyện khác.
  String get key => '$sourceId:${book.id}';
}
