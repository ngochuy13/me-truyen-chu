import 'package:flutter/material.dart';

import '../../services/metruyen_api.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';

class SourceTile extends StatelessWidget {
  final NovelSource source;
  final bool selected;

  /// Đang tắt — chỉ hiện khi người dùng bấm "Xem", để bật lại.
  final bool hidden;
  final VoidCallback onTap;

  /// `null` = không cho tắt (nguồn đang đăng nhập).
  final VoidCallback? onToggleHidden;
  const SourceTile({
    super.key,
    required this.source,
    required this.selected,
    required this.hidden,
    required this.onTap,
    required this.onToggleHidden,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final caps = source.capabilities;
    return Opacity(
      // Nguồn đã tắt vẫn mở được nhưng phải nhìn ra ngay là khác nhóm.
      opacity: hidden ? 0.6 : 1,
      child: GlassCard(
        style: selected ? GlassCardStyle.hero : GlassCardStyle.card,
        padding: AppSpace.rowPadding,
        // Đã tắt thì chọn thẳng cũng vô nghĩa — bật lại trước đã, công tắc
        // ngay bên phải.
        onTap: selected || hidden ? null : onTap,
        child: Row(
          children: [
            Icon(
              hidden
                  ? Icons.toggle_off_outlined
                  : selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? palette.accentOnSurface : palette.textFaint,
              size: 20,
            ),
            const SizedBox(width: AppSpace.normal + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          source.label,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ..._badges(context, caps),
                    ],
                  ),
                  if (source.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        source.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  Text(
                    hidden ? 'Đã tắt · ${source.host}' : source.host,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.textFaint,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onToggleHidden != null) ...[
              const SizedBox(width: AppSpace.tight),
              IconButton(
                tooltip: hidden
                    ? 'Bật lại — lấy truyện từ nguồn này'
                    : 'Tắt — bỏ nguồn này khỏi trang chủ và tìm kiếm',
                icon: Icon(
                  hidden
                      ? Icons.toggle_off_outlined
                      : Icons.toggle_on_outlined,
                  size: 22,
                ),
                color: palette.textFaint,
                visualDensity: VisualDensity.compact,
                onPressed: onToggleHidden,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Badge khả năng — chỉ hiện thứ **đáng nói** với người dùng:
  /// đồng bộ tiến độ (hay ngược lại: chỉ lưu máy), và đăng nhập Google.
  /// Icon-only nên mỗi badge kèm [Semantics] để screen-reader đọc đúng.
  List<Widget> _badges(BuildContext context, SourceCapabilities caps) {
    return [
      Semantics(
        label: caps.readingSync
            ? 'Đồng bộ tiến độ đọc'
            : 'Chỉ lưu tiến độ trên máy này',
        child: _badge(
          context,
          caps.readingSync
              ? Icons.cloud_done_outlined
              : Icons.cloud_off_outlined,
          tooltip: caps.readingSync
              ? 'Đồng bộ tiến độ đọc'
              : 'Chỉ lưu tiến độ trên máy này',
        ),
      ),
      if (source.googleAuth != null)
        Semantics(
          label: 'Có đăng nhập Google',
          child: _badge(
            context,
            Icons.login_rounded,
            tooltip: 'Có đăng nhập Google',
          ),
        ),
    ];
  }

  Widget _badge(
    BuildContext context,
    IconData icon, {
    required String tooltip,
  }) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: Icon(icon, size: 14, color: palette.textFaint),
      ),
    );
  }
}
