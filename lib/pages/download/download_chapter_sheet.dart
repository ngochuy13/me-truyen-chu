import 'package:flutter/material.dart';

import '../../widgets/pill_choice.dart';

/// Bottom sheet chọn số chương cần tải về, dạng dải chọn nhanh: 10 / 30 / 50 /
/// 100 / Hết. Mỗi pill bị clamp về số chương còn lại tính từ [anchor].
///
/// Trả về số chương đã chọn, hoặc `null` nếu người dùng đóng sheet. Khi
/// [available] <= 0 (đã hết chương) thì bên gọi không được mở sheet này —
/// không có gì để tải.
Future<int?> showDownloadChapterSheet(
  BuildContext context, {
  required int anchor,
  required int lastIndex,
  String? bookName,
}) {
  final available = (lastIndex - anchor + 1).clamp(1, 1 << 31);
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _DownloadChapterSheet(
      anchor: anchor,
      available: available,
      bookName: bookName,
    ),
  );
}

class _DownloadChapterSheet extends StatelessWidget {
  final int anchor;
  final int available;
  final String? bookName;

  const _DownloadChapterSheet({
    required this.anchor,
    required this.available,
    this.bookName,
  });

  static const _quick = [10, 30, 50, 100];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tải chương về',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${bookName == null ? '' : '$bookName · '}từ chương $anchor tới '
              'hết (${_label(available)} chương)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: 16),
            PillBar(
              children: [
                for (final n in _quick)
                  PillChoice(
                    label: _label(n.clamp(1, available)),
                    selected: false,
                    onTap: () =>
                        Navigator.of(context).pop(n.clamp(1, available)),
                  ),
                PillChoice(
                  label: 'Hết (${_label(available)})',
                  selected: false,
                  onTap: () => Navigator.of(context).pop(available),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Tải về file EPUB, đọc được cả khi không có mạng. Chương đã tải '
              'trước đó sẽ được bỏ qua.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Gọn số lượng chương: 1000 trở lên hiển thị dạng "1.000".
  static String _label(int n) {
    if (n >= 1000) {
      final s = n.toString();
      return '${s.substring(0, s.length - 3)}.${s.substring(s.length - 3)}';
    }
    return '$n';
  }
}
