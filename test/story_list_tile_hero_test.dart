import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/widgets/story_list_tile.dart';

const _story = Story(
  id: 'abc',
  name: 'Test Story',
  slug: 'test-story',
  synopsis: '',
  author: 'Author',
  statusName: 'Đang cập nhật',
  latestIndex: 1,
  poster: Poster(url: 'https://example.com/a.jpg'),
  sourceId: 'src-1',
);

Widget _wrap(Story story, {required bool useHero}) => MaterialApp(
  home: Scaffold(
    body: StoryListTile(story: story, onTap: () {}, useHero: useHero),
  ),
);

void main() {
  testWidgets('wraps cover in Hero only when useHero is on', (tester) async {
    await tester.pumpWidget(_wrap(_story, useHero: true));
    final hero = tester.widget<Hero>(find.byType(Hero));
    expect(hero.tag, 'story-cover-src-1-abc');
  });

  testWidgets('renders no Hero by default', (tester) async {
    await tester.pumpWidget(_wrap(_story, useHero: false));
    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('skips Hero when id or source is empty', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Story(
          id: '',
          name: 'Empty Key',
          slug: 'empty',
          synopsis: '',
          author: 'A',
          statusName: 'Đang cập nhật',
          latestIndex: 1,
          poster: Poster(url: 'https://example.com/a.jpg'),
          sourceId: '',
        ),
        useHero: true,
      ),
    );
    expect(find.byType(Hero), findsNothing);
  });
}
