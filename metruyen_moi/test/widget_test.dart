import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/main.dart';
import 'package:metruyen_moi/services/prefs.dart';

void main() {
  testWidgets('App shows navigation tabs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();

    await tester.pumpWidget(MeTruyenApp(prefs: prefs));
    await tester.pump();

    expect(find.text('Truyện mới'), findsWidgets);
    expect(find.text('Tài khoản'), findsOneWidget);
  });
}
