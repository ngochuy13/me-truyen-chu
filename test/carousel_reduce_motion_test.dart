import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/pages/home/hero_carousel.dart';

Story _story(int i) => Story(
  id: 'id$i',
  name: 'Story $i',
  slug: 's$i',
  synopsis: '',
  author: 'A',
  statusName: 'Đang cập nhật',
  latestIndex: 1,
  poster: Poster(url: 'https://example.com/$i.jpg'),
  sourceId: 'src',
);

Widget _wrap(List<Story> stories, {required bool reduceMotion}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: HeroCarousel(stories: stories, onTap: (_) {}),
    ),
  ),
);

PageController _pageOf(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!;

void main() {
  final stories = [_story(0), _story(1)];

  testWidgets('auto-advances when animations are enabled', (tester) async {
    await tester.pumpWidget(_wrap(stories, reduceMotion: false));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(_pageOf(tester).page, closeTo(1.0, 0.01));
  });

  testWidgets('stays on first page when reduce-motion is on', (tester) async {
    await tester.pumpWidget(_wrap(stories, reduceMotion: true));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(_pageOf(tester).page, closeTo(0.0, 0.01));
  });
}
