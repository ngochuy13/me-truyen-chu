import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Việc người dùng chọn cho một dòng trong danh sách "Đang đọc".
enum ReadingRowAction {
  /// Giấu khỏi danh sách — vẫn lấy lại được ở nhóm "Đang ẩn".
  hide,

  /// Bỏ giấu, trả về danh sách chính.
  restore,

  /// Xoá hẳn khỏi danh sách, kể cả nhóm "Đang ẩn".
  delete,
}

/// Bảng chọn của một dòng "Đang đọc" (nhấn giữ để mở).
///
/// Vuốt ngang chỉ gánh được một việc, mà dòng này có hai việc rất khác nhau —
/// *giấu* (đổi ý là lấy lại) và *xoá* (dọn hẳn). Nhét cả hai vào cử chỉ vuốt
/// thì kiểu gì cũng có người xoá nhầm truyện đang đọc dở.
///
/// Trả về `null` nếu người dùng đóng bảng mà không chọn gì.
Future<ReadingRowAction?> showReadingRowActions(
  BuildContext context, {
  required String title,
  required bool hidden,
}) {
  return showModalBottomSheet<ReadingRowAction>(
    context: context,
    showDragHandle: true,
    builder: (_) => _ReadingRowActions(title: title, hidden: hidden),
  );
}

class _ReadingRowActions extends StatelessWidget {
  final String title;
  final bool hidden;

  const _ReadingRowActions({required this.title, required this.hidden});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.section,
              0,
              AppSpace.section,
              AppSpace.normal,
            ),
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (hidden)
            _Action(
              icon: Icons.visibility_outlined,
              label: 'Hiện lại',
              onTap: () => Navigator.pop(context, ReadingRowAction.restore),
            )
          else
            _Action(
              icon: Icons.visibility_off_outlined,
              label: 'Ẩn khỏi danh sách',
              subtitle: 'Giữ tiến độ đọc, lấy lại được ở mục "Đang ẩn"',
              onTap: () => Navigator.pop(context, ReadingRowAction.hide),
            ),
          _Action(
            icon: Icons.delete_outline_rounded,
            label: 'Xoá khỏi danh sách',
            subtitle: 'Xoá cả tiến độ đọc đang lưu trên máy',
            danger: true,
            onTap: () => Navigator.pop(context, ReadingRowAction.delete),
          ),
          const SizedBox(height: AppSpace.normal),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final bool danger;
  final VoidCallback onTap;

  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = danger ? theme.colorScheme.error : null;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      onTap: onTap,
    );
  }
}
