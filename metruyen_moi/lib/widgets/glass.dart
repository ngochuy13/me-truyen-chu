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
    this.radius = 18,
    this.blur = 20,
    this.padding,
    this.opacity = 0.5,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Sáng: bề mặt trắng frosted khá đục (dễ đọc). Tối: phủ nhẹ.
    final fill = (dark ? Colors.white : Colors.white)
        .withValues(alpha: dark ? 0.10 : opacity);
    final border = Colors.white.withValues(alpha: dark ? 0.14 : 0.7);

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
                fill.withValues(alpha: (dark ? 0.10 : opacity) * 0.7),
              ],
            ),
            border: Border.all(color: border, width: 1),
            // Bóng đổ mềm + highlight trong (khối kính nổi lên).
            boxShadow: dark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Nền aurora base — sáng: dải trắng hơi ngả tím; tối: dùng surface.
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? [scheme.surface, scheme.surface]
                    : const [
                        Color(0xFFF6F7FA),
                        Color(0xFFF1F2F6),
                        Color(0xFFF4F1F7),
                      ],
              ),
            ),
          ),
        ),
        _blob(-90, -70, null, blobs[0], 260, dark: dark),
        _blob(180, null, -80, blobs[1 % blobs.length], 240, dark: dark),
        _blob(null, -60, 40, blobs[2 % blobs.length], 220,
            bottom: -80, dark: dark),
      ],
    );
  }

  Widget _blob(double? top, double? left, double? right, Color color,
      double size,
      {double? bottom, bool dark = false}) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Aurora dịu: alpha thấp để chỉ là lớp wash nhẹ, không chói.
            color: color.withValues(alpha: dark ? 0.22 : 0.3),
          ),
        ),
      ),
    );
  }
}
