import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/pages/reader/reader_settings_sheet.dart';
import 'package:metruyen_moi/theme/reader/reader_settings.dart';

const _initial = ReaderSettings(
  fontSize: 26,
  lineHeight: 1.3,
  themeId: 'sepia',
  fontId: 'noto-serif',
);

void main() {
  late List<ReaderSettings> changes;

  Future<void> openSheet(WidgetTester tester) async {
    changes = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showReaderSettings(
                context,
                settings: _initial,
                onChanged: changes.add,
              ),
              child: const Text('mở'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
  }

  testWidgets('bảng cài đặt hiện đủ các mục', (tester) async {
    await openSheet(tester);

    expect(find.text('Cỡ chữ'), findsOneWidget);
    expect(find.text('Giãn dòng'), findsOneWidget);
    expect(find.text('Màu nền'), findsOneWidget);
    expect(find.text('Font chữ'), findsOneWidget);
    // Mỗi font là một dòng, hiển thị bằng chính font đó.
    for (final font in kReaderFonts) {
      expect(find.text(font.name), findsOneWidget);
    }
  });

  testWidgets('chọn font thì bắn ra font mới', (tester) async {
    await openSheet(tester);

    await tester.tap(find.text('Lora'));
    await tester.pumpAndSettle();

    expect(changes.single.fontId, 'lora');
    expect(changes.single.themeId, _initial.themeId, reason: 'không đụng nền');
  });

  testWidgets('chọn màu nền thì bắn ra nền mới', (tester) async {
    await openSheet(tester);

    // Ô màu chỉ có hình, nhận diện qua nhãn trợ năng.
    await tester.tap(find.bySemanticsLabel('Tối'));
    await tester.pumpAndSettle();

    expect(changes.single.themeId, 'dark');
    expect(changes.single.fontSize, _initial.fontSize);
  });

  testWidgets('chọn lại đúng thứ đang dùng thì không bắn gì', (tester) async {
    await openSheet(tester);

    await tester.tap(find.text('Noto Serif'));
    await tester.pumpAndSettle();

    expect(changes, isEmpty);
  });

  testWidgets('kéo thanh cỡ chữ thì bắn ra cỡ mới', (tester) async {
    await openSheet(tester);

    // Kéo dư về bên phải để chắc chắn đụng max bất kể initial ở đâu.
    await tester.drag(find.byType(Slider).first, const Offset(1000, 0));
    await tester.pumpAndSettle();

    expect(changes, isNotEmpty);
    expect(changes.last.fontSize, greaterThan(_initial.fontSize));
    expect(changes.last.fontSize, lessThanOrEqualTo(kReaderFontMax));
  });
}
