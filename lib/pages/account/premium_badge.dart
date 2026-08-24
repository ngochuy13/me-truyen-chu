import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Badge quyền lợi — fill nhạt + viền cùng tông, không phải khối đặc.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: palette.warn.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppControl.menuRadius),
        border: Border.all(color: palette.warn.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium,
            size: AppControl.iconSizeChip,
            color: palette.warn,
          ),
          const SizedBox(width: AppSpace.tight),
          Text(
            'Premium',
            style: TextStyle(
              color: palette.warn,
              fontSize: 11.5,
              fontWeight: AppControl.fontWeight,
            ),
          ),
        ],
      ),
    );
  }
}
