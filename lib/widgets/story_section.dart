import 'package:flutter/material.dart';

/// Tiêu đề một mục ở màn hình chính: title + link "Xem thêm" (tùy chọn).
///
/// Có [onSeeAll] thì bấm vào **cả tiêu đề** cũng mở được — người dùng nhắm vào
/// chữ "Cùng đăng bởi Vô Ưu" chứ không đi tìm cái nút nhỏ bên phải.
class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const SectionHeader({super.key, required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Padding(
      // Lề phải nhỏ vì TextButton đã có padding trong — chevron rơi đúng mép
      // nội dung, thẳng hàng với lề 16 của container.
      padding: const EdgeInsets.fromLTRB(16, 20, 4, 10),
      child: Row(
        children: [
          // Expanded (không phải Flexible + Spacer): hai flex 1 chia đôi khoảng
          // trống làm "Xem thêm" trôi ra giữa, lệch theo độ dài tiêu đề.
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (onSeeAll != null)
            TextButton.icon(
              onPressed: onSeeAll,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('Xem thêm'),
            ),
        ],
      ),
    );
    if (onSeeAll == null) return header;
    return InkWell(onTap: onSeeAll, child: header);
  }
}
