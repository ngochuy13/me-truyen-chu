import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/main.dart';

void main() {
  testWidgets('App shows navigation tabs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MeTruyenApp());
    // Chờ prefs load nền xong rồi dựng RootShell.
    await tester.pumpAndSettle();

    expect(find.text('Truyện mới'), findsWidgets);
    expect(find.text('Tài khoản'), findsOneWidget);
  });

  // Bảo vệ chống lỗi bố cục kiểu "lồng scrollable trong scrollable" (viewport
  // unbounded height) — từng làm treo tab Tài khoản sau khi thêm bộ chọn nguồn.
  testWidgets('Tab Tài khoản render được, không lỗi bố cục', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MeTruyenApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tài khoản'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Không được có exception dựng/bố cục nào.
    expect(tester.takeException(), isNull);
    // Tab Tài khoản chỉ còn form đăng nhập; 'Nguồn truyện' là tab riêng.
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
}
