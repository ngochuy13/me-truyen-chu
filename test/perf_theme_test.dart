import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/theme/app_theme.dart';

/// Đo chi phí CPU dựng ThemeData (light+dark) — baseline trước/sau khi memoize.
/// Làm ấm trước rồi đo 200 cặp để so sánh steady-state công bằng.
void main() {
  test('theme build cost (warm + 200x light+dark)', () {
    // Làm ấm JIT + kích any static final init một lần.
    for (var i = 0; i < 3; i++) {
      AppTheme.light();
      AppTheme.dark();
    }
    final sw = Stopwatch()..start();
    for (var i = 0; i < 200; i++) {
      AppTheme.light();
      AppTheme.dark();
    }
    sw.stop();
    final ms = sw.elapsedMicroseconds / 1000;
    // ignore: avoid_print
    print(
      'THEME_BENCH warm+200x light+dark = ${ms.toStringAsFixed(2)}ms '
      '(${(ms / 200).toStringAsFixed(4)}ms mỗi cặp)',
    );
  });
}
