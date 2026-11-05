import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import 'reader_auto_scroller.dart';

/// Viên điều khiển tự cuộn nổi trên trang: tạm dừng/chạy, chậm/nhanh, tắt.
/// Chỉ hiện khi đang tự cuộn.
class ReaderAutoScrollBar extends StatelessWidget {
  final ReaderAutoScroller scroller;
  final ReaderTheme theme;
  final double speed;
  final ValueChanged<double> onSpeedChanged;

  const ReaderAutoScrollBar({
    super.key,
    required this.scroller,
    required this.theme,
    required this.speed,
    required this.onSpeedChanged,
  });

  /// Mỗi lần bấm chậm/nhanh đổi chừng này px/giây.
  static const _step = 10.0;

  void _nudge(double delta) => onSpeedChanged(
    (speed + delta).clamp(kAutoScrollSpeedMin, kAutoScrollSpeedMax),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AutoScrollState>(
      valueListenable: scroller.state,
      builder: (context, state, _) {
        if (state == AutoScrollState.off) return const SizedBox.shrink();
        final onBg = theme.text;
        final running = state == AutoScrollState.running;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            // Mặt kính mờ — thấy chữ phía sau, không che hẳn dòng đang đọc.
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: theme.bg.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: onBg.withValues(alpha: 0.12)),
                ),
                child: IconTheme(
                  data: IconThemeData(color: onBg),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: running ? 'Tạm dừng' : 'Chạy tiếp',
                        onPressed: scroller.togglePause,
                        icon: Icon(
                          running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Chậm hơn',
                        onPressed: speed <= kAutoScrollSpeedMin
                            ? null
                            : () => _nudge(-_step),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          speed.round().toString(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: onBg,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Nhanh hơn',
                        onPressed: speed >= kAutoScrollSpeedMax
                            ? null
                            : () => _nudge(_step),
                        icon: const Icon(Icons.add_rounded),
                      ),
                      IconButton(
                        tooltip: 'Tắt tự cuộn',
                        onPressed: scroller.stop,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
