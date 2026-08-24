import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/theme/app_theme.dart';
import 'package:metruyen_moi/widgets/related_stories.dart';

/// Dải "Cùng tác giả" / "Cùng đăng bởi" là phần phụ của trang chi tiết: rỗng
/// hay lỗi thì phải **biến mất hẳn**, và không được kê lại chính truyện đang xem.
void main() {
  // Tên dài -> tên tràn sang dòng thứ hai, ca thẻ cao nhất.
  String nameOf(String id) =>
      'Truyện $id có cái tên dài tới mức phải xuống hẳn dòng thứ hai';

  /// Bản "đầy đủ nhất": tên 2 dòng + điểm + ngày ra chương — thẻ cao nhất có
  /// thể, đúng ca dễ tràn nhất của dải ngang.
  Story story(String id) => Story(
    id: id,
    name: nameOf(id),
    slug: 'truyen-$id',
    synopsis: '',
    author: 'Tác giả',
    statusName: 'Đang ra',
    latestIndex: 10,
    reviewScore: 4.9,
    newChapAt: DateTime(2026, 8, 9),
    poster: const Poster(),
  );

  Future<void> pump(
    WidgetTester tester,
    Future<List<Story>> Function() load, {
    String excludeId = 'me',
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: RelatedStories(
            title: 'Cùng tác giả',
            load: load,
            excludeId: excludeId,
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('rỗng -> ẩn cả tiêu đề', (tester) async {
    await pump(tester, () async => const []);

    expect(find.text('Cùng tác giả'), findsNothing);
  });

  testWidgets('lỗi mạng -> ẩn, không ném ra trang chi tiết', (tester) async {
    await pump(tester, () async => throw const ApiException('mất mạng'));

    expect(find.text('Cùng tác giả'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loại truyện đang xem khỏi dải', (tester) async {
    await pump(tester, () async => [story('me'), story('khac')]);

    expect(find.text('Cùng tác giả'), findsOneWidget);
    expect(find.text(nameOf('me')), findsNothing);
    expect(find.text(nameOf('khac')), findsOneWidget);
  });

  testWidgets('chỉ còn mỗi truyện đang xem -> ẩn luôn', (tester) async {
    await pump(tester, () async => [story('me')]);

    expect(find.text('Cùng tác giả'), findsNothing);
  });
}
