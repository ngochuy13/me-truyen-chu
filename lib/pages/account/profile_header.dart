import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../theme/tokens.dart';
import '../../utils/image_cache.dart';
import '../../widgets/glass_card.dart';
import 'premium_badge.dart';

/// Đầu trang hồ sơ — card tiêu điểm **duy nhất** của màn này (guide §8.3),
/// thay cho khối gradient đặc kiểu cũ.
class ProfileHeader extends StatelessWidget {
  final AppUser user;
  const ProfileHeader({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final hasAvatar = user.avatar != null && user.avatar!.isNotEmpty;
    return GlassCard(
      style: GlassCardStyle.hero,
      padding: const EdgeInsets.all(AppSpace.section - 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: palette.accentMuted,
            // foregroundImage vẽ ảnh lên trên child — giữ icon làm nền để nếu
            // ảnh tải lỗi/hỏng thì vòng tròn vẫn có biểu tượng, không để trống.
            foregroundImage: hasAvatar
                ? CachedNetworkImageProvider(
                    user.avatar!,
                    maxWidth: decodeWidth(context, 60),
                    errorListener: (_) {},
                  )
                : null,
            child: const Icon(Icons.person, size: 30, color: Colors.white),
          ),
          const SizedBox(width: AppSpace.loose),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpace.tight - 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                if (user.isPremium) ...[
                  const SizedBox(height: AppSpace.normal),
                  const PremiumBadge(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
