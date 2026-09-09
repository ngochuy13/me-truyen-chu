import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/theme/app_theme.dart';
import 'package:metruyen_moi/theme/tokens.dart';

/// Chặn lại cái bẫy đã làm nhãn thể loại ở trang chi tiết mờ tịt không đọc nổi.
///
/// `RawChip` **không** gọi `.resolve()` trên `labelStyle`, nó chỉ resolve riêng
/// trường `color`. Gói cả TextStyle vào `WidgetStateTextStyle` thì Flutter đọc
/// nó như `TextStyle()` rỗng: mất cỡ chữ, mất độ đậm, mất màu — nhãn rơi về màu
/// mặc định nhạt hoét. Test này đọc đúng style mà chip *thật sự vẽ ra*.
TextStyle _renderedChipLabelStyle(WidgetTester tester) {
  final text = tester.widget<Text>(find.text('Khoa Huyễn'));
  final defaults = DefaultTextStyle.of(
    tester.element(find.text('Khoa Huyễn')),
  );
  return defaults.style.merge(text.style);
}

Future<void> _pumpChip(WidgetTester tester, ThemeData theme) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: const Scaffold(
        body: Center(child: Chip(label: Text('Khoa Huyễn'))),
      ),
    ),
  );
}

void main() {
  testWidgets('nhãn Chip lấy đúng cỡ/độ đậm/màu từ chipTheme (light)', (
    tester,
  ) async {
    final theme = AppTheme.light();
    await _pumpChip(tester, theme);

    final style = _renderedChipLabelStyle(tester);
    expect(style.fontSize, AppControl.pillFontSize);
    expect(style.fontWeight, AppControl.fontWeight);
    expect(style.color, const AppPalette(Brightness.light).textSecondary);
  });

  testWidgets('nhãn Chip lấy đúng màu từ chipTheme (dark)', (tester) async {
    await _pumpChip(tester, AppTheme.dark());

    final style = _renderedChipLabelStyle(tester);
    expect(style.fontSize, AppControl.pillFontSize);
    expect(style.color, const AppPalette(Brightness.dark).textSecondary);
  });
}
