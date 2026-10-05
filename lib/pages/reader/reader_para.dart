import 'package:flutter/material.dart';

import '../../widgets/skeleton.dart';

/// Một dòng văn giả cho [ReaderSkeleton], tự nhấp nháy bằng opacity.
class ReaderPara extends StatelessWidget {
  final Color opacity;
  final double width;
  final double height;

  const ReaderPara({
    super.key,
    required this.opacity,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: opacity,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    final anim = SkeletonPulseScope.of(context);
    return anim == null ? box : FadeTransition(opacity: anim, child: box);
  }
}
