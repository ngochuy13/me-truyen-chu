import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/pages/reader/reader_auto_scroller.dart';
import 'package:metruyen_moi/pages/reader/reader_paragraph_tracker.dart';
import 'package:metruyen_moi/pages/reader/reader_text_pane.dart';
import 'package:metruyen_moi/theme/reader/reader_settings.dart';

const _settings = ReaderSettings(
  fontSize: 18,
  lineHeight: 1.5,
  themeId: 'light',
  fontId: 'noto-serif',
);

ChapterContent _chapter(int paragraphs) => ChapterContent(
  id: 'c1',
  bookId: 'b1',
  name: 'Chương 1',
  index: 1,
  paragraphs: [for (var i = 0; i < paragraphs; i++) 'Đoạn $i: ${'chữ ' * 40}'],
  isLocked: false,
);

Future<void> _pumpPane(
  WidgetTester tester, {
  required ScrollController scroll,
  required ReaderParagraphTracker tracker,
  ValueChanged<int>? onLongPress,
}) async {
  tester.view.physicalSize = const Size(400, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ReaderTextPane(
          content: _chapter(60),
          liveSettings: ValueNotifier(_settings),
          scrollController: scroll,
          tracker: tracker,
          onParagraphLongPress: onLongPress,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tracker biết đoạn nào đang ở đầu màn', (tester) async {
    final scroll = ScrollController();
    final tracker = ReaderParagraphTracker();
    await _pumpPane(tester, scroll: scroll, tracker: tracker);

    expect(tracker.firstVisible(scroll.position), 0);

    scroll.jumpTo(3000);
    await tester.pump();
    final top = tracker.firstVisible(scroll.position)!;
    expect(top, greaterThan(5));
    // Đoạn được báo phải đúng là đoạn đang chạm mép trên khung nhìn.
    final box = tester.getRect(find.textContaining('Đoạn $top:'));
    expect(box.top, lessThanOrEqualTo(0));
    expect(box.bottom, greaterThan(0));
  });

  testWidgets('nhấn giữ đoạn văn báo đúng chỉ số', (tester) async {
    final pressed = <int>[];
    await _pumpPane(
      tester,
      scroll: ScrollController(),
      tracker: ReaderParagraphTracker(),
      onLongPress: pressed.add,
    );

    await tester.longPress(find.textContaining('Đoạn 1:'));
    expect(pressed, [1]);
  });

  testWidgets('tự cuộn: chạy theo tốc độ, giữ tay thì dừng, hết chương thì '
      'xin chương sau', (tester) async {
    final scroll = ScrollController();
    var reachedEnd = 0;
    await _pumpPane(tester, scroll: scroll, tracker: ReaderParagraphTracker());
    final auto = ReaderAutoScroller(
      controller: scroll,
      speed: () => 100,
      onReachEnd: () {
        reachedEnd++;
        return false; // không còn chương sau -> tự tắt
      },
    );
    addTearDown(auto.dispose);

    auto.start();
    await tester.pump(); // khung đầu chỉ mốc thời gian
    await tester.pump(const Duration(seconds: 1));
    expect(scroll.offset, closeTo(100, 5));

    auto.hold();
    final held = scroll.offset;
    await tester.pump(const Duration(seconds: 1));
    expect(scroll.offset, held);

    auto.release();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(ReaderAutoScroller.endPause);
    expect(reachedEnd, 1);
    expect(auto.state.value, AutoScrollState.off);
  });
}
