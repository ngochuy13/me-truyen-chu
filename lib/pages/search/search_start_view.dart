import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../widgets/status_views.dart';
import 'history_suggestion_chip.dart';
import 'hot_story_card.dart';

/// Màn tìm kiếm khi **chưa gõ gì**: lịch sử tìm + dải "Đọc nhiều" gom từ mọi
/// nguồn đang bật. Cả hai đều trống thì về empty state thông thường.
class SearchStartView extends StatelessWidget {
  final List<String> history;
  final List<Story> hot;
  final bool hotLoading;
  final ValueChanged<String> onPickHistory;
  final VoidCallback onClearHistory;
  final ValueChanged<Story> onOpenStory;

  const SearchStartView({
    super.key,
    required this.history,
    required this.hot,
    required this.hotLoading,
    required this.onPickHistory,
    required this.onClearHistory,
    required this.onOpenStory,
  });

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty && hot.isEmpty && !hotLoading) {
      return const EmptyView(
        icon: Icons.search,
        message: 'Nhập tên truyện để tìm kiếm.',
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (history.isNotEmpty) ...[
            _label(context, 'Gần đây'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in history)
                  HistorySuggestionChip(
                    label: q,
                    onTap: () => onPickHistory(q),
                  ),
                TextButton(
                  onPressed: onClearHistory,
                  child: const Text('Xoá lịch sử'),
                ),
              ],
            ),
            if (hot.isNotEmpty || hotLoading) const SizedBox(height: 22),
          ],
          if (hotLoading)
            const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (hot.isNotEmpty) ...[
            _label(context, 'Đọc nhiều'),
            SizedBox(
              height: 205,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: hot.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) => HotStoryCard(
                  story: hot[i],
                  onTap: () => onOpenStory(hot[i]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}
