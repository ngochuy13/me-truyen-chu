import 'package:flutter/material.dart';

import '../models/story.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';
import 'app_cover.dart';
import 'glass_card.dart';
import 'source_count_badge.dart';
import 'source_tag.dart';
import 'story_cover.dart';
import 'vip_badge.dart';

/// Thẻ hiển thị một truyện trong danh sách.
///
/// [trailing] cho phép màn hình gọi tuỳ biến phần bên phải (vd: tiến độ đọc).
class StoryListTile extends StatelessWidget {
  /// Bìa mặc định của thẻ danh sách (Tìm kiếm).
  static const double coverWidth = 66;

  /// Bìa lớn — Trang chủ và "Đang đọc". Người dùng lướt chọn / nhận ra truyện
  /// bằng cái bìa chứ không bằng cách đọc tên; bìa 66 trên iPhone nhỏ như tem.
  static const double coverWidthLarge = 88;

  /// Tỉ lệ bìa truyện, giữ chung cho mọi cỡ để không thẻ nào méo ảnh.
  static const double coverAspect = 92 / 66;

  static double coverHeight(double width) => width * coverAspect;

  final Story story;
  final VoidCallback onTap;

  /// Menu phụ của dòng (ẩn / xoá...) — mở bằng nhấn giữ *và* chuột phải.
  /// `null` thì tắt hẳn cả hai.
  final VoidCallback? onMenu;
  final Widget? trailing;

  /// Có bọc [Hero] cho bìa để chạy animation bìa -> chi tiết hay không.
  /// Tag hero phải duy nhất trên cùng một route nên chỉ bật ở danh sách đã
  /// dedup theo (nguồn, id); search/related/đang đọc giữ mặc định tắt.
  final bool useHero;

  /// Ưu tiên hiển thị "ngày đăng" thay vì "ngày ra chương cuối"
  /// (dùng khi đang sắp xếp theo "Mới đăng").
  final bool preferPublished;

  /// Bề ngang ảnh bìa — xem [coverWidth] / [coverWidthLarge].
  final double cover;

  /// Đệm trong thẻ. Danh sách dài siết lại cho vừa nhiều dòng hơn một màn.
  final EdgeInsets padding;

  /// Canh dọc phần chữ so với bìa. Bìa lớn cao hơn khối chữ, canh `start` để
  /// lại một mảng trống dưới đáy thẻ — canh giữa thì khoảng thừa chia đều và
  /// biến mất khỏi mắt.
  final CrossAxisAlignment alignment;

  const StoryListTile({
    super.key,
    required this.story,
    required this.onTap,
    this.onMenu,
    this.trailing,
    this.useHero = false,
    this.preferPublished = false,
    this.cover = coverWidth,
    this.padding = const EdgeInsets.all(12),
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Tag hero cần (nguồn, id) để duy nhất; dữ liệu hỏng đừng bọc hero nữa, để
    // navigation về chi tiết không tìm nhầm/nhận bừa một bìa.
    final canHero = useHero && story.sourceId.isNotEmpty && story.id.isNotEmpty;
    return GlassCard(
      onTap: onTap,
      onLongPress: onMenu,
      onSecondaryTap: onMenu,
      padding: padding,
      child: Row(
        crossAxisAlignment: alignment,
        children: [
          // GlassCard bên ngoài đã có bóng card -> tắt bóng riêng của bìa để
          // mỗi thẻ chỉ vẽ một lớp shadow (đỡ giật khi cuộn danh sách dài).
          if (canHero)
            Hero(
              tag: 'story-cover-${story.sourceId}-${story.id}',
              child: StoryCover(
                url: story.poster.list,
                width: cover,
                height: coverHeight(cover),
                shadow: false,
              ),
            )
          else
            StoryCover(
              url: story.poster.list,
              width: cover,
              height: coverHeight(cover),
              shadow: false,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        story.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                    ),
                    if (story.showVip) ...[
                      const SizedBox(width: 6),
                      const VipBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        story.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.palette.textFaint,
                        ),
                      ),
                    ),
                    if (story.sourceCount > 1) ...[
                      const SizedBox(width: 6),
                      SourceCountBadge(count: story.sourceCount),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                // Không có điểm sao thì đừng chừa chỗ cho nó: hai SizedBox
                // chồng nhau đẩy dòng meta xuống một khoảng trống vô nghĩa.
                if (story.reviewScore > 0) ...[
                  _RatingRow(score: story.reviewScore),
                  const SizedBox(height: 6),
                ],
                _MetaRow(story: story, preferPublished: preferPublished),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Thẻ truyện dạng dọc (bìa trên, thông tin dưới) — dùng cho lưới desktop.
class StoryPosterCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  final bool preferPublished;
  const StoryPosterCard({
    super.key,
    required this.story,
    required this.onTap,
    this.preferPublished = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final url = story.poster.cover ?? story.poster.list;
    // Tính một lần rồi dùng cho cả điều kiện hiện + dòng ngày — tránh gọi lại
    // tileDate() lần thứ hai trong cùng một build.
    final date = story.tileDate(published: preferPublished);
    return GlassCard(
      onTap: onTap,
      clip: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bìa tỉ lệ cố định 3:4 -> mọi thẻ cùng chiều cao ảnh, không nhấp nhô.
          AspectRatio(
            aspectRatio: 3 / 4,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (url != null && url.isNotEmpty)
                  AppCover(
                    url: url,
                    fit: BoxFit.cover,
                    radius: 0,
                    placeholderIconSize: 32,
                  )
                else
                  _ph(scheme),
                if (story.statusName.isNotEmpty)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: _StatusPill(text: story.statusName),
                  ),
                if (story.sourceCount > 1)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: SourceCountBadge(
                      count: story.sourceCount,
                      onCover: true,
                    ),
                  ),
                // Góc dưới bìa còn trống; căn trái trong cả bề ngang để tên
                // nguồn dài cắt đuôi thay vì tràn khỏi ảnh.
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (story.showVip) ...[
                          const VipBadge(onCover: true),
                          const SizedBox(height: 6),
                        ],
                        SourceTag(sourceId: story.sourceId, onCover: true),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Phần chữ co giãn để lấp phần cao còn lại của ô lưới (không tràn).
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    story.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.palette.textFaint,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      if (story.reviewScore > 0) ...[
                        Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: Colors.amber.shade600,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          story.reviewScore.toStringAsFixed(1),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                      ] else
                        const Spacer(),
                      Icon(
                        Icons.menu_book_rounded,
                        size: 14,
                        color: context.palette.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${story.latestIndex}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (date != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          preferPublished
                              ? Icons.new_releases_outlined
                              : Icons.schedule_rounded,
                          size: 12,
                          color: context.palette.textFaint,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            timeAgo(date),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: context.palette.textFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ph(ColorScheme scheme) => Container(
    color: scheme.surfaceContainerHighest,
    child: Icon(Icons.menu_book_rounded, color: scheme.outline),
  );
}

class _RatingRow extends StatelessWidget {
  final double score;
  const _RatingRow({required this.score});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final full = score.floor();
    final half = (score - full) >= 0.5;
    return Row(
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            i < full
                ? Icons.star_rounded
                : (i == full && half
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
            size: 15,
            color: Colors.amber.shade600,
          ),
        const SizedBox(width: 5),
        Text(
          score.toStringAsFixed(1),
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  final Story story;
  final bool preferPublished;
  const _MetaRow({required this.story, this.preferPublished = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final date = story.tileDate(published: preferPublished);
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Meta(
          icon: Icons.menu_book_rounded,
          text: 'C.${story.latestIndex}',
          style: muted,
        ),
        if (story.viewCount > 0)
          _Meta(
            icon: Icons.visibility_rounded,
            text: compactNumber(story.viewCount),
            style: muted,
          ),
        if (date != null)
          _Meta(
            icon: preferPublished
                ? Icons.new_releases_outlined
                : Icons.schedule_rounded,
            text: timeAgo(date),
            style: muted,
          ),
        // Điều kiện ở đây chứ không để SourceTag tự ẩn: Wrap vẫn chừa khoảng
        // `spacing` cho một ô rỗng.
        if (story.sourceId.isNotEmpty) SourceTag(sourceId: story.sourceId),
        if (story.statusName.isNotEmpty) _StatusPill(text: story.statusName),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final TextStyle? style;
  const _Meta({required this.icon, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: style?.color),
        const SizedBox(width: 4),
        // Cột chữ hẹp lại (bìa lớn + huy hiệu tiến độ trên màn điện thoại) là
        // mấy mẩu meta này tràn ngay. Cho co lại và cắt đuôi thay vì vẽ vạch
        // vàng-đen ra giữa thẻ.
        Flexible(
          child: Text(
            text,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  const _StatusPill({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = text.contains('Full') || text.contains('Hoàn');
    final bg = done
        ? Colors.green.withValues(alpha: 0.15)
        : theme.colorScheme.primaryContainer;
    final fg = done
        ? Colors.green.shade700
        : theme.colorScheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
