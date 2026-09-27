import 'package:flutter/material.dart';

import '../../services/auth.dart';
import '../../services/reading_sync_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';

/// Dòng "tủ truyện đang kéo về / đã kéo / lỗi" dưới hồ sơ — lượt kéo chạy nền
/// sau đăng nhập, nên đây là chỗ duy nhất người dùng biết nó đã xong chưa và
/// có đủ không. Chưa chạy lần nào (nguồn không đồng bộ) thì không hiện gì.
class ReadingSyncRow extends StatelessWidget {
  final AuthController auth;
  const ReadingSyncRow({super.key, required this.auth});

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<ReadingSyncState>(
        valueListenable: auth.readingSync,
        builder: (context, s, _) {
          if (s.phase == ReadingSyncPhase.idle) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: AppSpace.normal),
            child: GlassCard(
              padding: AppSpace.rowPadding,
              child: Row(
                children: [
                  _leading(context, s),
                  const SizedBox(width: AppSpace.normal),
                  Expanded(
                    child: Text(
                      _message(s),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (!s.isRunning)
                    TextButton(
                      onPressed: auth.syncReadings,
                      child: Text(
                        s.phase == ReadingSyncPhase.failed
                            ? 'Thử lại'
                            : 'Kéo lại',
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );

  static String _message(ReadingSyncState s) => switch (s.phase) {
    ReadingSyncPhase.running => 'Đang kéo tủ truyện về… ${s.count} bộ',
    ReadingSyncPhase.done => 'Đã đồng bộ ${s.count} bộ từ tủ truyện.',
    ReadingSyncPhase.failed =>
      'Kéo tủ truyện bị lỗi (đã về ${s.count} bộ): ${s.message}',
    ReadingSyncPhase.idle => '',
  };

  static Widget _leading(BuildContext context, ReadingSyncState s) {
    final palette = context.palette;
    return switch (s.phase) {
      ReadingSyncPhase.running => const SizedBox.square(
        dimension: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      ReadingSyncPhase.failed => Icon(
        Icons.sync_problem_rounded,
        size: 18,
        color: palette.warn,
      ),
      _ => Icon(
        Icons.cloud_done_outlined,
        size: 18,
        color: palette.textSecondary,
      ),
    };
  }
}
