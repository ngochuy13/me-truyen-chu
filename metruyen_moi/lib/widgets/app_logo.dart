import 'package:flutter/material.dart';

/// Logo thương hiệu: khối bo góc gradient với biểu tượng sách mở.
/// Dùng ở app bar, màn đăng nhập... [showText] để kèm tên app.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showText;

  const AppLogo({super.key, this.size = 40, this.showText = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.35),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Icon(Icons.auto_stories_rounded,
          color: Colors.white, size: size * 0.56),
    );

    if (!showText) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.32),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Mê Truyện',
                style: TextStyle(
                    fontSize: size * 0.46,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    color: scheme.onSurface)),
            Text('CHỮ',
                style: TextStyle(
                    fontSize: size * 0.26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    color: scheme.primary)),
          ],
        ),
      ],
    );
  }
}
