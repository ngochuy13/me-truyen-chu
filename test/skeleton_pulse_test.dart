import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/widgets/skeleton.dart';

Widget _wrap(Widget child, {bool reduceMotion = false}) => Theme(
  data: ThemeData(),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: child,
    ),
  ),
);

void main() {
  testWidgets('skeleton boxes share one pulse', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SkeletonPulse(
          child: Column(
            children: [
              SkeletonBox(width: 20, height: 20),
              SkeletonBox(width: 40, height: 20),
            ],
          ),
        ),
      ),
    );
    // Mỗi box bọc một FadeTransition riêng, nhưng cả hai dùng chung đúng một
    // Animation — một controller cho cả khối, không phải mỗi box một ticker.
    final fades = tester
        .widgetList<FadeTransition>(find.byType(FadeTransition))
        .toList();
    expect(fades.length, 2);
    expect(identical(fades[0].opacity, fades[1].opacity), isTrue);
  });

  testWidgets('reduce-motion disables skeleton pulse', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SkeletonPulse(child: SkeletonBox(width: 20, height: 20)),
        reduceMotion: true,
      ),
    );
    expect(find.byType(FadeTransition), findsNothing);
  });
}
