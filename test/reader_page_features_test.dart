import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/pages/reader/reader_top_bar.dart';
import 'package:metruyen_moi/pages/reader_page.dart';
import 'package:metruyen_moi/services/content_filter.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/theme/app_theme.dart';

import 'support/fake_backend.dart';

/// Nguồn giả có 5 chương, mỗi chương 40 đoạn dài — đủ để cuộn/lật trang.
class _ChapterBackend extends FakeBackend {
  static const count = 5;

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async => [
    for (var i = 1; i <= count; i++)
      ChapterNavItem(id: 'c$i', number: i, isLocked: false, name: 'Tên $i'),
  ];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final n = int.parse(id.substring(1));
    return ChapterContent(
      id: id,
      bookId: 'b1',
      name: 'Chương $n',
      index: n,
      paragraphs: [
        for (var i = 0; i < 40; i++) 'C$n đoạn $i. ${'chữ ' * 30}',
        'Đọc truyện tại RACNGUON.COM',
      ],
      isLocked: false,
    );
  }
}

Future<(Prefs, ScrollController Function())> _open(
  WidgetTester tester, {
  Future<void> Function(Prefs)? before,
  bool fromDetail = false,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await Prefs.load();
  await before?.call(prefs);
  final source = fakeSource(id: 'reader-src', build: _ChapterBackend.new);
  final api = MeTruyenApi(source: source, localReadings: prefs.localReadings);
  final reader = ReaderPage(
    api: api,
    prefs: prefs,
    chapterId: 'c1',
    book: fakeStory('Truyện thử', id: 'b1'),
  );
  await tester.pumpWidget(
    MaterialApp(
      // Theme thật của app — để route dùng đúng bộ transition đang phát hành.
      theme: AppTheme.light(),
      home: fromDetail ? _DetailStub(reader: reader) : reader,
    ),
  );
  if (fromDetail) {
    await tester.tap(find.text('Đọc'));
  }
  await _settle(tester);
  // Bộ điều khiển cuộn của cột chữ (không phải PrimaryScrollController).
  ScrollController scroll() =>
      tester.widget<ListView>(find.byType(ListView)).controller!;
  return (prefs, scroll);
}

/// Trình đọc mở epub offline bằng I/O thật (không chạy trong fake-async) và
/// khung xương lúc chờ thì nháy mãi -> cho I/O chạy thật rồi mới dựng khung.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Thế chỗ trang chi tiết truyện: một nút mở trình đọc bằng MaterialPageRoute
/// y như `DetailPage` làm.
class _DetailStub extends StatelessWidget {
  final Widget reader;
  const _DetailStub({required this.reader});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Trang chi tiết'),
          FilledButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => reader)),
            child: const Text('Đọc'),
          ),
        ],
      ),
    ),
  );
}

double _topBarBottom(WidgetTester tester) =>
    tester.getRect(find.byType(ReaderTopBar)).bottom;

void main() {
  testWidgets(
    'iOS: vuốt từ rìa trái qua phải trong trình đọc -> về trang chi tiết',
    (tester) async {
      await _open(tester, fromDetail: true);
      expect(find.byType(ReaderPage), findsOneWidget);

      await tester.dragFrom(const Offset(4, 400), const Offset(320, 0));
      await tester.pumpAndSettle();

      expect(find.byType(ReaderPage), findsNothing);
      expect(find.text('Trang chi tiết'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  test(
    'chỉ iOS dùng transition Cupertino (có vuốt back); nơi khác giữ Calm',
    () {
      final builders = AppTheme.light().pageTransitionsTheme.builders;
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
      for (final p in [
        TargetPlatform.android,
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        expect(builders[p], isA<CalmPageTransitions>(), reason: '$p');
      }
    },
  );

  testWidgets('chạm giữa màn: ẩn rồi hiện lại thanh công cụ', (tester) async {
    await _open(tester);
    expect(_topBarBottom(tester), greaterThan(0));

    await tester.tapAt(const Offset(200, 400));
    await tester.pumpAndSettle();
    expect(_topBarBottom(tester), lessThanOrEqualTo(0), reason: 'đã ẩn');

    await tester.tapAt(const Offset(200, 400));
    await tester.pumpAndSettle();
    expect(_topBarBottom(tester), greaterThan(0), reason: 'hiện lại');
  });

  testWidgets('chạm mép phải lật xuống một màn, mép trái lật lên', (
    tester,
  ) async {
    final (_, scroll) = await _open(
      tester,
      before: (p) =>
          p.saveReaderSettings(p.readerSettings.copyWith(tapToPage: true)),
    );
    expect(scroll().offset, 0);

    await tester.tapAt(const Offset(380, 400));
    await tester.pumpAndSettle();
    final paged = scroll().offset;
    expect(paged, greaterThan(500), reason: 'gần trọn một màn 800px');
    expect(paged, lessThan(800), reason: 'chừa lại một dòng làm mốc');

    await tester.tapAt(const Offset(20, 400));
    await tester.pumpAndSettle();
    expect(scroll().offset, 0);
  });

  testWidgets('quy tắc lọc dẹp chữ rác; thêm quy tắc là lọc lại ngay', (
    tester,
  ) async {
    final (prefs, _) = await _open(tester);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Đọc truyện tại RACNGUON.COM'),
      600,
      scrollable: scrollable,
    );
    expect(find.text('Đọc truyện tại RACNGUON.COM'), findsOneWidget);

    await prefs.contentRules.upsert(
      const ContentRule(id: 1, find: 'đọc truyện tại racnguon.com'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('RACNGUON'), findsNothing);
  });

  testWidgets('bấm dấu trang: lưu đúng chương và đoạn đang ở đầu màn', (
    tester,
  ) async {
    final (prefs, scroll) = await _open(tester);
    scroll().jumpTo(2500);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Đánh dấu trang'));
    await tester.pumpAndSettle();

    final marks = prefs.bookmarks.of(fakeSource(id: 'reader-src'), 'b1');
    expect(marks, hasLength(1));
    expect(marks.single.chapterId, 'c1');
    expect(marks.single.paragraph, greaterThan(3));
    expect(
      marks.single.snippet,
      startsWith('C1 đoạn ${marks.single.paragraph}'),
    );
    expect(find.textContaining('Đã đánh dấu'), findsOneWidget);
  });

  testWidgets('mục lục: gõ số chương rồi Enter là nhảy tới', (tester) async {
    await _open(tester);

    await tester.tap(find.byTooltip('Mục lục'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '4');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await _settle(tester);

    expect(find.text('Chương 4'), findsWidgets);
    expect(find.textContaining('C4 đoạn 0.'), findsOneWidget);
  });
}
