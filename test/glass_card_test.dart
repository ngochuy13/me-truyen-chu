import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/theme/app_theme.dart';
import 'package:metruyen_moi/widgets/glass_card.dart';

/// Card phải có nền **đục ở mọi điểm**, nếu không chữ nằm trên nền cửa sổ và
/// mất tương phản.
///
/// Bẫy đã dính: `BoxDecoration` bỏ qua `color` khi có `gradient` — đặt cả hai
/// thì nền biến mất, chỉ còn lớp wash trong suốt.
void main() {
  Future<BoxDecoration> decorationOf(
    WidgetTester tester, {
    required GlassCardStyle style,
    required Brightness brightness,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: Scaffold(
          body: GlassCard(style: style, child: const Text('Nội dung')),
        ),
      ),
    );
    await tester.pump();
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(GlassCard),
        matching: find.byType(DecoratedBox),
      ),
    );
    return box.decoration as BoxDecoration;
  }

  for (final style in GlassCardStyle.values) {
    for (final brightness in Brightness.values) {
      testWidgets('$style/$brightness: nền đục hoàn toàn', (tester) async {
        final d = await decorationOf(
          tester,
          style: style,
          brightness: brightness,
        );

        // Có gradient thì mọi điểm dừng phải đục; không thì phải có màu nền.
        if (d.gradient case final LinearGradient g) {
          for (final c in g.colors) {
            expect(c.a, 1.0, reason: 'điểm dừng gradient bị trong suốt');
          }
        } else {
          expect(d.color, isNotNull, reason: 'card không có nền');
          expect(d.color!.a, 1.0);
        }
      });
    }
  }

  testWidgets('hero có tint accent nhưng vẫn khác nền cửa sổ', (tester) async {
    final hero = await decorationOf(
      tester,
      style: GlassCardStyle.hero,
      brightness: Brightness.light,
    );
    final plain = await decorationOf(
      tester,
      style: GlassCardStyle.card,
      brightness: Brightness.light,
    );

    final heroTop = (hero.gradient! as LinearGradient).colors.first;
    expect(
      heroTop,
      isNot(plain.color),
      reason: 'hero phải nổi hơn card thường',
    );
  });
}
