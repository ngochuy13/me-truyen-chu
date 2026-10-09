import 'dart:ui';

import 'package:flutter/material.dart';

import '../../widgets/app_cover.dart';
import '../../widgets/story_cover.dart';
import '../../widgets/vip_badge.dart';
import '../../models/story.dart';

/// Nền header: bìa phóng to + làm mờ + lớp phủ gradient, cùng bìa nhỏ nổi lên.
class HeaderBackground extends StatelessWidget {
  final Story story;
  const HeaderBackground({super.key, required this.story});

  @override
  Widget build(BuildContext context) {
    final url = story.poster.cover;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url != null && url.isNotEmpty)
          // Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ (disk cache qua AppCover).
          AppCover(url: url, fit: BoxFit.cover, placeholderIconSize: 40),
        BackdropFilter(
          // Blur toàn màn hình là nguồn drop-frame chính khi cuộn header pinned
          // (BackdropFilter phải composite toàn vùng). Giảm sigma 24 -> 10 để
          // mượt trên máy yếu mà mắt thường khó thấy khác biệt — blur nhẹ cảm
          // nhận được vì phía sau là ảnh bìa cùng một sắc.
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(color: Colors.black.withValues(alpha: 0.35)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.15),
                Colors.black.withValues(alpha: 0.75),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 70, 16, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Hero(
                tag: 'story-cover-${story.sourceId}-${story.id}',
                child: StoryCover(
                  url: story.poster.cover,
                  width: 108,
                  height: 150,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      story.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.edit_outlined,
                          size: 15,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            story.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                    if (story.showVip || story.statusName.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (story.showVip) const VipBadge(onCover: true),
                          if (story.statusName.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                story.statusName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
