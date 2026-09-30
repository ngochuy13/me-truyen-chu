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
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (onSeeAll != null) const Icon(Icons.chevron_right_rounded),
          const Spacer(),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('Xem thêm')),
        ],
      ),
    );
    if (onSeeAll == null) return header;
    return InkWell(onTap: onSeeAll, child: header);
  }
}
