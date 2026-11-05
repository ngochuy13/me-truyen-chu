import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Trạng thái tự cuộn mà thanh điều khiển cần vẽ.
enum AutoScrollState { off, running, paused }

/// Tự cuộn chữ đều tay theo tốc độ px/giây — đọc rảnh tay.
///
/// - Chạm giữ màn hình ([hold]) thì tạm dừng, nhả ra ([release]) thì chạy tiếp,
///   để người dùng kéo lùi đọc lại một đoạn mà không phải bấm tắt.
/// - Cuộn tới đáy chương thì nghỉ [endPause] rồi gọi [onReachEnd] để trình đọc
///   chuyển chương; chương mới hiện ra thì trình đọc gọi [chapterChanged] để
///   cuộn tiếp từ đầu. Không có chương sau thì tự tắt.
class ReaderAutoScroller {
  ReaderAutoScroller({
    required this.controller,
    required this.speed,
    required this.onReachEnd,
  }) {
    _ticker = Ticker(_tick, debugLabel: 'reader-auto-scroll');
  }

  final ScrollController controller;

  /// Tốc độ hiện hành (px/giây) — đọc lại mỗi khung để đổi tốc độ có hiệu lực
  /// ngay mà không cần khởi động lại.
  final double Function() speed;

  /// Cuộn hết chương. Trả `false` khi không còn chương sau -> tự tắt.
  final bool Function() onReachEnd;

  /// Nghỉ ở đáy chương trước khi lật sang chương sau — kịp đọc dòng cuối.
  static const endPause = Duration(milliseconds: 1500);

  /// Chương mới vừa gắn vào: chờ chừng này cho trình đọc khôi phục chỗ đọc
  /// xong rồi mới cuộn, kẻo hai bên giành nhau vị trí.
  static const resumeDelay = Duration(milliseconds: 800);

  final ValueNotifier<AutoScrollState> state = ValueNotifier(
    AutoScrollState.off,
  );

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _held = false;
  bool _waitingChapter = false;
  Timer? _timer;

  bool get active => state.value != AutoScrollState.off;

  void start() {
    _waitingChapter = false;
    state.value = AutoScrollState.running;
    _run();
  }

  void stop() {
    _timer?.cancel();
    _waitingChapter = false;
    _ticker.stop();
    state.value = AutoScrollState.off;
  }

  void toggle() => active ? stop() : start();

  /// Bấm nút tạm dừng / chạy tiếp trên thanh điều khiển.
  void togglePause() {
    if (state.value == AutoScrollState.running) {
      _ticker.stop();
      state.value = AutoScrollState.paused;
      return;
    }
    if (state.value == AutoScrollState.paused) start();
  }

  /// Ngón tay đặt xuống màn hình: nhường quyền cuộn cho người dùng.
  void hold() {
    _held = true;
    _ticker.stop();
  }

  void release() {
    _held = false;
    _run();
  }

  /// Trình đọc vừa đổi sang chương khác.
  void chapterChanged() {
    if (!_waitingChapter) return;
    _waitingChapter = false;
    _timer?.cancel();
    _timer = Timer(resumeDelay, _run);
  }

  void dispose() {
    _timer?.cancel();
    _ticker.dispose();
    state.dispose();
  }

  void _run() {
    if (state.value != AutoScrollState.running || _held || _waitingChapter) {
      return;
    }
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    if (!controller.hasClients) return;
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final pos = controller.position;
    if (pos.pixels >= pos.maxScrollExtent) {
      _ticker.stop();
      _waitingChapter = true;
      _timer?.cancel();
      _timer = Timer(endPause, () {
        if (!onReachEnd()) stop();
      });
      return;
    }
    final next = (pos.pixels + speed() * dt).clamp(0.0, pos.maxScrollExtent);
    controller.jumpTo(next);
  }
}
