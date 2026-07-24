import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/pages/reader/reader_scroll_keeper.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_progress.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';

/// Đoạn văn cao thấp khác nhau — giống chương truyện thật, và là lý do
/// `maxScrollExtent` của `ListView.builder` chỉ là ước lượng.
Widget _chapter(ScrollController controller) => MaterialApp(
  home: Scaffold(
    body: ListView.builder(
      controller: controller,
      itemCount: 300,
      itemBuilder: (_, i) =>
          SizedBox(height: 40 + (i % 7) * 25, child: Text('doan$i')),
    ),
  ),
);

/// Chạy hết các nhịp nhắm lại vị trí của [ReaderScrollKeeper.restore].
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
}

/// Đoạn văn đang nằm trên cùng màn hình.
String _topParagraph(WidgetTester tester) =>
    tester.widgetList<Text>(find.byType(Text)).first.data!;

void main() {
  const layout = 'noto-serif|19.0|1.75|800.0';

  late Prefs prefs;
  late ScrollController controller;
  late ReaderScrollKeeper keeper;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
    controller = ScrollController();
    keeper = ReaderScrollKeeper(
      controller: controller,
      store: prefs.progress,
      source: kMetruyenChuSource,
      bookId: 'b1',
    );
    keeper.useLayout(layout);
  });

  tearDown(() {
    keeper.dispose();
    controller.dispose();
  });

  Future<void> saveSpot(double offset, {String at = layout}) =>
      prefs.progress.save(
        kMetruyenChuSource,
        bookId: 'b1',
        chapterId: 'c1',
        spot: ReadingSpot(offset: offset, ratio: 0.5, layout: at),
      );

  testWidgets('mở lại chương thì về đúng chỗ đã đọc dở', (tester) async {
    // Chỗ đúng: cuộn tay tới 17000 xem đang ở đoạn nào. Dùng controller riêng
    // để keeper không bắt được cú cuộn dàn dựng này.
    final reference = ScrollController();
    await tester.pumpWidget(_chapter(reference));
    reference.jumpTo(17000);
    await tester.pump();
    final expected = _topParagraph(tester);
    reference.dispose();

    await saveSpot(17000);

    // Mở lại chương từ đầu.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_chapter(controller));
    expect(controller.offset, 0);

    keeper.restore('c1');
    await _settle(tester);

    expect(controller.offset, closeTo(17000, 1));
    expect(_topParagraph(tester), expected);
  });

  testWidgets('chương chưa đọc thì nằm nguyên ở đầu', (tester) async {
    await tester.pumpWidget(_chapter(controller));
    keeper.restore('chua-doc');
    await _settle(tester);

    expect(controller.offset, 0);
  });

  testWidgets('đổi cỡ chữ thì vẫn về gần chỗ cũ', (tester) async {
    await saveSpot(17000);
    await tester.pumpWidget(_chapter(controller));

    // Người dùng phóng chữ -> chữ ngắt dòng khác, offset cũ hết trỏ đúng.
    keeper.useLayout('noto-serif|26.0|1.75|800.0');
    keeper.restore('c1');
    await _settle(tester);

    // Không còn chính xác tuyệt đối, nhưng phải bám theo tỉ lệ 0.5 đã lưu.
    expect(controller.offset, greaterThan(0));
    expect(
      controller.offset / controller.position.maxScrollExtent,
      closeTo(0.5, 0.05),
    );
  });

  testWidgets('cuộn tới đâu ghi lại tới đó', (tester) async {
    await tester.pumpWidget(_chapter(controller));
    keeper.restore('c1');
    await _settle(tester);

    controller.jumpTo(4321);
    await tester.pump();
    // Vượt qua nhịp ghi (500ms) để bộ đếm bắn.
    await tester.pump(const Duration(seconds: 1));

    final saved = prefs.progress.spot(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
    );
    expect(saved?.offset, closeTo(4321, 1));
    expect(saved?.layout, layout);
  });

  testWidgets('rời trình đọc thì chốt luôn tiến độ đang treo', (tester) async {
    await tester.pumpWidget(_chapter(controller));
    keeper.restore('c1');
    await _settle(tester);

    controller.jumpTo(6789);
    await tester.pump();
    // Chưa tới nhịp ghi -> chưa có gì trong máy.
    expect(
      prefs.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1'),
      isNull,
    );

    keeper.flush();
    await tester.pump();

    expect(
      prefs.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(6789, 1),
    );
  });

  testWidgets('lúc mở chương không ghi đè chỗ đọc dở bằng vị trí 0', (
    tester,
  ) async {
    await saveSpot(17000);
    await tester.pumpWidget(_chapter(controller));

    keeper.restore('c1');
    await _settle(tester);
    // Nhịp ghi có bắn trong lúc đang nhắm lại vị trí cũng không được phá dữ liệu.
    await tester.pump(const Duration(seconds: 1));

    expect(
      prefs.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(17000, 1),
    );
  });
}
