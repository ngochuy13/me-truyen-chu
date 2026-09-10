import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/aggregate/source_api_pool.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/pages/reading_page.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/utils/route_observer.dart';
import 'package:metruyen_moi/services/sources/truyendichfull/truyendichfull_backend.dart';

Story _book(String id) => Story(
  id: id,
  name: 'Kiếm Đế',
  slug: '',
  synopsis: '',
  author: 'Ai đó',
  statusName: 'Đang ra',
  latestIndex: 200,
  chapterCount: 200,
  poster: const Poster(url: 'https://x/cover.jpg'),
);

void main() {
  // Trình đọc ghi tiến độ vào `LocalReadingsStore` mỗi lần lật chương, và tab
  // "Đang đọc" nằm ngay dưới route đó. Back ra là phải thấy đúng chương vừa
  // đọc, không phải bản chụp lúc mở tab.
  testWidgets(
    'Đang đọc: quay lại từ trình đọc -> hàng truyện hiện chương mới',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await Prefs.load();
      final api = MeTruyenApi(
        source: kTruyenDichFullSource,
        localReadings: prefs.localReadings,
      );
      final auth = AuthController(api: api, prefs: prefs);
      addTearDown(auth.dispose);

      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1'),
        chapterId: 'c5',
        chapterIndex: 5,
      );

      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          navigatorObservers: [appRouteObserver],
          home: ReadingPage(
            api: api,
            pool: SourceApiPool(prefs: prefs, primary: api),
            prefs: prefs,
            auth: auth,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chương 5'), findsOneWidget);

      // Mở trình đọc (route che lên tab), đọc tới chương 42, rồi back ra.
      unawaited(
        navKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('reader')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await prefs.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b1'),
        chapterId: 'c42',
        chapterIndex: 42,
      );

      navKey.currentState!.pop();
      await tester.pumpAndSettle();

      expect(find.text('Chương 42'), findsOneWidget);
      expect(find.text('Chương 5'), findsNothing);
    },
  );
}
