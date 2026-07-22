import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/theme/app_theme.dart';
import 'package:metruyen_moi/widgets/pill_choice.dart';

/// Pill đang chọn có nền accent đặc -> nhãn **bắt buộc** là trắng. Trước đây
/// bảng xếp hạng dùng `ChoiceChip` thô nên chữ giữ màu mực tối trên nền xanh.
void main() {
  Future<Color?> labelColor(
    WidgetTester tester, {
    required bool selected,
    required Brightness brightness,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        // MaterialApp lerp theme trong 200ms -> phải settle mới đọc đúng màu.
        themeAnimationDuration: Duration.zero,
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: Scaffold(
          body: PillChoice(label: 'Nổi bật', selected: selected, onTap: () {}),
        ),
      ),
    );
    await tester.pump();
    return tester.widget<Text>(find.text('Nổi bật')).style?.color;
  }

  testWidgets('đang chọn -> chữ trắng (cả sáng lẫn tối)', (tester) async {
    for (final b in Brightness.values) {
      expect(
        await labelColor(tester, selected: true, brightness: b),
        Colors.white,
        reason: 'chữ pill active phải trắng ở $b',
      );
    }
  });

  testWidgets('không chọn -> chữ phụ, không phải trắng', (tester) async {
    for (final b in Brightness.values) {
      final color = await labelColor(tester, selected: false, brightness: b);
      expect(color, AppPalette(b).textSecondary);
      expect(color, isNot(Colors.white));
    }
  });

  testWidgets('cả hàng pill cùng chiều cao', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: PillBar(
            children: [
              const PillChoice(label: 'A', selected: true),
              const PillChoice(label: 'B', selected: false),
              const PillChoice(label: 'C', selected: false, showChevron: true),
            ],
          ),
        ),
      ),
    );

    final heights = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((w) => (w.constraints ?? const BoxConstraints()).maxHeight)
        .toSet();
    expect(heights, {AppControl.pillHeight});
  });
}
