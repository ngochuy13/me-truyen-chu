import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../services/aggregate/cross_source_search.dart';
import '../../theme/tokens.dart';
import 'other_sources_controller.dart';
import 'source_card.dart';

/// Block "Nguồn truyện" ở trang chi tiết: nguồn đang xem + cùng truyện này ở
/// các nguồn khác (biết sẵn từ thẻ gộp, hoặc vừa dò được), kèm số chương để
/// thấy ngay nguồn nào đủ chương hơn. Chạm một nguồn để đọc ở đó.
class OtherSourcesSection extends StatelessWidget {
  final OtherSourcesController controller;

  /// Số chương của bản đang xem — mốc so "+N chương".
  final int currentChapters;
  final ValueChanged<Story> onPick;

  const OtherSourcesSection({
    super.key,
    required this.controller,
    required this.currentChapters,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final options = controller.options;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(controller: controller, count: options.length),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SourceCard(
                      sourceId: controller.currentSourceId,
                      chapters: currentChapters,
                      current: true,
                    ),
                    for (final s in options)
                      Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: SourceCard(
                          sourceId: s.sourceId,
                          chapters: chapterTotal(s),
                          extra: currentChapters > 0
                              ? chapterTotal(s) - currentChapters
                              : 0,
                          onTap: () => onPick(s),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final OtherSourcesController controller;
  final int count;

  const _Header({required this.controller, required this.count});

  String get _status {
    if (controller.searching) {
      return controller.total == 0
          ? 'Đang dò ở nguồn khác…'
          : 'Đang dò ${controller.done}/${controller.total} nguồn…';
    }
    return count == 0 ? 'Chưa thấy ở nguồn khác' : 'Có ở $count nguồn khác';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final faint = context.palette.textFaint;
    return Row(
      children: [
        Text(
          'Nguồn truyện',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 10),
        if (controller.searching) ...[
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.6, color: faint),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            _status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(color: faint),
          ),
        ),
        if (!controller.searching)
          IconButton(
            tooltip: 'Dò lại ở nguồn khác',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.refresh_rounded, size: 18, color: faint),
            onPressed: controller.retry,
          ),
      ],
    );
  }
}
