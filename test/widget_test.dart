import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/main.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

void main() {
  testWidgets('App shows navigation tabs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MeTruyenApp());
    // Chờ prefs load nền xong rồi dựng RootShell.
    await tester.pumpAndSettle();

    expect(find.text('Truyện mới'), findsWidgets);
    // "Tài khoản" và "Tải xuống" đã gộp thành một tab "Cài đặt".
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Tài khoản'), findsNothing);
    expect(find.text('Tải xuống'), findsNothing);
  });

  // Bảo vệ chống lỗi bố cục kiểu "lồng scrollable trong scrollable" (viewport
  // unbounded height) — từng làm treo tab Tài khoản. Rủi ro đó CAO hơn sau khi
  // gộp: khối Tài khoản giờ nằm trong ListView của tab Cài đặt.
  testWidgets('Tab Cài đặt render được, không lỗi bố cục', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MeTruyenApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cài đặt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Không được có exception dựng/bố cục nào.
    expect(tester.takeException(), isNull);
    // Khối Tài khoản (chưa đăng nhập -> form) nằm ngay trong tab Cài đặt.
    expect(find.text('Đăng nhập Mê Truyện Chữ'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
  });

  // Tab Nguồn truyện là tab điều hướng riêng, hiển thị danh sách nguồn.
  testWidgets('Tab Nguồn truyện render được', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MeTruyenApp());
    await tester.pumpAndSettle();

    // Nhãn trên thanh điều hướng là 'Nguồn' (ngắn cho vừa tab), còn tiêu đề
    // trang mới là 'Nguồn truyện' — bấm nhãn tab rồi soi tiêu đề trang.
    await tester.tap(find.text('Nguồn'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text('Nguồn truyện'), findsOneWidget);
  });

  // Chấm đỏ trên tab "Đang đọc" là lý do người dùng mở lại app — nó phải hiện
  // ngay lúc dựng shell, không đợi mở tab đó ra mới đếm.
  testWidgets('chấm đỏ báo truyện vừa ra chương mới', (tester) async {
    SharedPreferences.setMockInitialValues({
      'local_readings': jsonEncode([
        {
          'source': SourceRegistry.fallback.id,
          'bookId': 'x',
          'chapterId': 'c10',
          'chapterIndex': 10,
          'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
          'seenLatest': 100,
          'book': {'id': 'x', 'name': 'Truyện X', 'latest': 103},
        },
      ]),
    });
    await tester.pumpWidget(const MeTruyenApp());
    await tester.pumpAndSettle();

    // Một truyện có chương mới -> chấm đếm "1" (không phải 3 chương).
    expect(find.widgetWithText(Badge, '1'), findsOneWidget);
  });
}
