import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Một dòng văn giả cho [ReaderSkeleton], tự nhấp nháy bằng opacity.
class ReaderPara extends StatefulWidget {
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
  State<ReaderPara> createState() => _ReaderParaState();
}

class _ReaderParaState extends State<ReaderPara>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
    lowerBound: 0.35,
    upperBound: 0.75,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) => Opacity(opacity: _ctrl.value, child: child),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.opacity,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}
