import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/main.dart';

void main() {
  testWidgets('App shows title', (WidgetTester tester) async {
    await tester.pumpWidget(const MeTruyenApp());
    expect(find.text('Truyện Mới Nhất'), findsOneWidget);
  });
}
