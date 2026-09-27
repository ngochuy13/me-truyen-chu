/// Pha của lượt kéo tủ "Đang đọc" từ máy chủ nguồn về máy.
enum ReadingSyncPhase { idle, running, done, failed }

/// Trạng thái lượt kéo tủ truyện — để màn Tài khoản nói được "đang kéo N bộ",
/// "đã kéo N bộ" hay "lỗi gì", thay vì im lặng như trước (tủ 788 bộ chỉ về ~20
/// bộ mà không một dòng báo lỗi).
class ReadingSyncState {
  final ReadingSyncPhase phase;

  /// Số truyện đã kéo về (đang chạy: tới giờ; xong: tổng).
  final int count;

  /// Lý do lỗi, chỉ có ở [ReadingSyncPhase.failed].
  final String message;

  const ReadingSyncState._(this.phase, {this.count = 0, this.message = ''});

  static const idle = ReadingSyncState._(ReadingSyncPhase.idle);

  const ReadingSyncState.running(int count)
    : this._(ReadingSyncPhase.running, count: count);

  const ReadingSyncState.done(int count)
    : this._(ReadingSyncPhase.done, count: count);

  const ReadingSyncState.failed(String message, {int count = 0})
    : this._(ReadingSyncPhase.failed, count: count, message: message);

  bool get isRunning => phase == ReadingSyncPhase.running;
}
