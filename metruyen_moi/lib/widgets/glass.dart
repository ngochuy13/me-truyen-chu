import 'dart:ui';

import 'package:flutter/material.dart';

/// Bề mặt "kính mờ" (glassmorphism / liquid glass): làm mờ nền phía sau,
/// phủ lớp trong mờ + viền sáng mảnh + ánh highlight nhẹ.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final double opacity;
  final VoidCallback? onTap;

  const GlassContainer({
    super.key,
    required this.child,
    this.radius = 20,
    this.blur = 18,
    this.padding,
    this.opacity = 0.16,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = (dark ? Colors.white : Colors.white).withValues(alpha: opacity);
    final border = Colors.white.withValues(alpha: dark ? 0.18 : 0.55);

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                fill,
                fill.withValues(alpha: opacity * 0.5),
              ],
            ),
            border: Border.all(color: border, width: 1.2),
          ),
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      content = Stack(
        children: [
          content,
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
              ),
            ),
          ),
        ],
      );
    }
    return content;
  }
}

/// Nền trang trí "liquid": các đốm màu mờ trôi trên nền nhạt.
/// Đặt phía sau nội dung (trong Stack) để lớp kính mờ ở trên hiện rõ.
class LiquidBackground extends StatelessWidget {
  final List<Color> blobs;
  const LiquidBackground({super.key, required this.blobs});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  scheme.surface,
                  Color.alphaBlend(
                      blobs.first.withValues(alpha: 0.05), scheme.surface),
                ],
              ),
            ),
          ),
        ),
        _blob(-90, -70, null, blobs[0], 260),
        _blob(180, null, -80, blobs[1 % blobs.length], 240),
        _blob(null, -60, 40, blobs[2 % blobs.length], 220, bottom: -80),
      ],
    );
  }

  Widget _blob(double? top, double? left, double? right, Color color,
      double size,
      {double? bottom}) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}
