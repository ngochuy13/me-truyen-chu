import 'package:flutter/material.dart';

import '../../models/reading.dart';
import '../../services/source/source_registry.dart';
import '../../theme/tokens.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/story_list_tile.dart';

/// Bố cục một dòng trong danh sách "Đang đọc".
///
/// Thẻ thật và khung xương phải đọc **cùng** bộ số này, không thì list nhảy
/// một nấc đúng lúc dữ liệu về. Bìa lớn hơn danh sách thường vì đây là tủ
/// truyện riêng — người dùng nhận ra truyện bằng cái bìa, không phải bằng tên.
class ReadingRowMetrics {
  ReadingRowMetrics._();

  static const double cover = StoryListTile.coverWidthLarge;
  static const EdgeInsets padding = EdgeInsets.all(10);

  /// Khoảng cách giữa hai dòng — khít, để một màn chứa được nhiều truyện.
  static const double gap = 6;

  /// Trần bề ngang của huy hiệu tiến độ.
  ///
  /// Cột chữ dùng `Expanded` nên nó chỉ được phần *còn thừa*: huy hiệu tự do
  /// nở theo nhãn nguồn dài ("TruyenDichFull") là bóp tên truyện xuống còn vài
  /// chục pixel trên màn điện thoại. Chặn trần ở đây, phần thừa cắt đuôi.
  static const double badgeMaxWidth = 132;
}

/// Nút "..." mở bảng ẩn/xoá của một dòng.
///
/// Cử chỉ không thôi là chưa đủ: bản macOS không vuốt được mà cũng chẳng ai
/// nhấn giữ bằng chuột, nên phải có một nút **nhìn thấy được**. Nhấn giữ và
/// chuột phải vẫn chạy, đây chỉ là lối vào mà người dùng tìm ra được.
class ReadingRowMenuButton extends StatelessWidget {
  final VoidCallback onPressed;
  const ReadingRowMenuButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Ẩn hoặc xoá truyện',
      visualDensity: VisualDensity.compact,
      iconSize: 20,
      color: context.palette.textFaint,
      icon: const Icon(Icons.more_vert_rounded),
      onPressed: onPressed,
    );
  }
}

/// Nền đỏ hiện ra sau lưng dòng đang vuốt để ẩn.
class HideSwipeBackground extends StatelessWidget {
  const HideSwipeBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_off_rounded,
            size: 18,
            color: theme.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 6),
          Text(
            'Ẩn',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung xương cho danh sách "Đang đọc" lúc tải lần đầu.
class ReadingSkeletonList extends StatelessWidget {
  const ReadingSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: const [
          _RowSkeleton(),
          SizedBox(height: ReadingRowMetrics.gap),
          _RowSkeleton(),
          SizedBox(height: ReadingRowMetrics.gap),
          _RowSkeleton(),
          SizedBox(height: ReadingRowMetrics.gap),
          _RowSkeleton(),
        ],
      ),
    );
  }
}

/// Khung xương một dòng — khớp cỡ bìa/đệm của thẻ thật để list không nhảy.
class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) => const StoryListTileSkeleton(
    cover: ReadingRowMetrics.cover,
    padding: ReadingRowMetrics.padding,
  );
}

/// Huy hiệu tiến độ đọc ở bên phải mỗi dòng.
class ProgressBadge extends StatelessWidget {
  final Reading reading;
  const ProgressBadge({super.key, required this.reading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: ReadingRowMetrics.badgeMaxWidth,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (reading.freshChapters > 0) ...[
            _FreshPill(count: reading.freshChapters),
            const SizedBox(height: 3),
          ],
          _Line(
            'Chương ${reading.chapterIndex}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          if (reading.remaining > 0)
            _Line(
              'còn ${reading.remaining} chương',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          const SizedBox(height: 3),
          _Line(
            SourceRegistry.byId(reading.source).label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outlineVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

/// Một dòng của huy hiệu: luôn một hàng, quá dài thì cắt đuôi.
class _Line extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const _Line(this.text, {this.style});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: style,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.end,
  );
}

/// Viên "N chương mới" — thứ duy nhất trên dòng dùng màu nền đặc, vì nó là lý
/// do người dùng mở lại tab này.
class _FreshPill extends StatelessWidget {
  final int count;
  const _FreshPill({required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count chương mới',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
