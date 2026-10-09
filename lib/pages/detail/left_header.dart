import 'dart:ui';

import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../widgets/app_cover.dart';
import '../../widgets/story_cover.dart';
import '../../widgets/vip_badge.dart';

/// Header dọc cho cột trái ở bố cục desktop.
class LeftHeader extends StatelessWidget {
  final Story story;
  const LeftHeader({super.key, required this.story});

  @override
  Widget build(BuildContext context) {
    final url = story.poster.cover;
    // Không đặt chiều cao cố định: Stack tự co theo cột nội dung -> không tràn.
    return Stack(
      children: [
        Positioned.fill(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (url != null && url.isNotEmpty)
                // Ảnh nền bị làm mờ -> giải mã cỡ nhỏ là đủ (disk cache qua AppCover).
                AppCover(url: url, fit: BoxFit.cover, placeholderIconSize: 40),
              BackdropFilter(
                // Cùng lý do với HeaderBackground: blur 30 trên vùng header
                // desktop rộng đắt nhất page này. Hạ sigma cho cuộn/đổi chương
                // mượt, mất mát thị giác không đáng kể.
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(color: Colors.black.withValues(alpha: 0.4)),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.1),
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Hero(
                tag: 'story-cover-${story.sourceId}-${story.id}',
                child: StoryCover(
                  url: story.poster.cover,
                  width: 130,
                  height: 182,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                story.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                story.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
              if (story.showVip) ...[
                const SizedBox(height: 10),
                const VipBadge(onCover: true),
              ],
              if (story.statusName.isNotEmpty) ...[
                const SizedBox(height: 10),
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
            ],
          ),
        ),
      ],
    );
  }
}
