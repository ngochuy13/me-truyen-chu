import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../utils/formatters.dart';
import '../../widgets/skeleton.dart';

class StatsRow extends StatelessWidget {
  final Story story;
  final bool loading;
  const StatsRow({super.key, required this.story, required this.loading});

  @override
  Widget build(BuildContext context) {
    // Mỗi chỉ số hiện ngay nếu dữ liệu đã có sẵn (danh sách đem sang), chỉ hiện
    // vòng quay khi giá trị thực sự còn thiếu và vẫn đang tải chi tiết.
    final viewsKnown = story.viewCount > 0 || !loading;
    final scoreKnown = story.reviewScore > 0 || !loading;
    final chaptersKnown = story.chapterCount > 0 || !loading;
    final bookmarksKnown = story.bookmarkCount > 0 || !loading;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          _stat(
            context,
            compactNumber(story.viewCount),
            'Lượt xem',
            Icons.visibility_rounded,
            known: viewsKnown,
          ),
          _divider(context),
          _stat(
            context,
            story.reviewScore.toStringAsFixed(1),
            'Đánh giá',
            Icons.star_rounded,
            known: scoreKnown,
          ),
          _divider(context),
          _stat(
            context,
            '${story.chapterCount}',
            'Chương',
            Icons.menu_book_rounded,
            known: chaptersKnown,
          ),
          _divider(context),
          _stat(
            context,
            compactNumber(story.bookmarkCount),
            'Cất giữ',
            Icons.bookmark_rounded,
            known: bookmarksKnown,
          ),
        ],
      ),
    );
    // Chỉ bọc pulse khi còn box nào đang chờ dữ liệu — nếu không có skeleton thì
    // đừng để một ticker lặp vô ích chạy mãi trên trang chi tiết.
    return loading ? SkeletonPulse(child: row) : row;
  }

  Widget _divider(BuildContext context) =>
      Container(width: 1, height: 34, color: Theme.of(context).dividerColor);

  Widget _stat(
    BuildContext context,
    String value,
    String label,
    IconData icon, {
    required bool known,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(height: 5),
          known
              ? Text(
                  value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                )
              : SkeletonBox(
                  width: 34,
                  height: 15,
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}
