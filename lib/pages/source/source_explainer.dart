import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';

/// Lời giải thích hai vai trò của màn này.
///
/// Cần thiết vì mô hình vừa đổi: trước đây chọn nguồn là đổi luôn nội dung
/// trang chủ, giờ chọn nguồn chỉ đổi tài khoản đăng nhập. Không nói ra thì
/// người dùng bấm chọn nguồn rồi ngồi chờ trang chủ đổi mà nó không đổi.
class SourceExplainer extends StatelessWidget {
  final int activeCount;
  const SourceExplainer({super.key, required this.activeCount});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.loose,
        AppSpace.normal,
        AppSpace.loose,
        0,
      ),
      child: GlassCard(
        padding: AppSpace.rowPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: palette.textFaint,
            ),
            const SizedBox(width: AppSpace.normal),
            Expanded(
              child: Text(
                'Trang chủ đang gom truyện từ $activeCount nguồn đang bật. '
                'Chọn nguồn ở đây chỉ đổi tài khoản đăng nhập; dùng công tắc '
                'bên phải để bỏ một nguồn khỏi trang chủ.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
