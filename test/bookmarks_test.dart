import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/bookmarks.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_progress.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

Bookmark _mark({
  required int at,
  String chapterId = 'c1',
  int chapterIndex = 1,
  int paragraph = 0,
}) => Bookmark(
  createdAt: at,
  chapterId: chapterId,
  chapterIndex: chapterIndex,
  chapterName: 'Tên',
  paragraph: paragraph,
  snippet: 'đoạn $paragraph',
  spot: const ReadingSpot(offset: 120, ratio: 0.25, layout: 'L'),
);

void main() {
  late BookmarkStore store;
  final source = SourceRegistry.all.first;
  final other = SourceRegistry.all.last;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = (await Prefs.load()).bookmarks;
  });

  test('lưu rồi đọc lại đủ trường, sắp theo chương rồi đoạn', () async {
    await store.add(source, 'b', _mark(at: 1, chapterIndex: 5));
    await store.add(source, 'b', _mark(at: 2, chapterId: 'c0', paragraph: 9));
    await store.add(source, 'b', _mark(at: 3, chapterId: 'c0', paragraph: 2));

    final marks = store.of(source, 'b');
    expect(marks.map((m) => m.createdAt), [3, 2, 1]);
    expect(marks.last.spot.offset, 120);
    expect(marks.last.spot.ratio, 0.25);
    expect(marks.last.spot.layout, 'L');
  });

  test('đánh dấu lại đúng đoạn cũ thì thay, không nhân đôi', () async {
    await store.add(source, 'b', _mark(at: 1, paragraph: 4));
    await store.add(source, 'b', _mark(at: 2, paragraph: 4));
    expect(store.of(source, 'b').single.createdAt, 2);
  });

  test('tách theo nguồn + truyện; xoá đúng một dấu', () async {
    await store.add(source, 'b', _mark(at: 1));
    await store.add(source, 'b', _mark(at: 2, paragraph: 1));
    await store.add(other, 'b', _mark(at: 3));

    await store.remove(source, 'b', store.of(source, 'b').first);
    expect(store.of(source, 'b').single.createdAt, 2);
    expect(store.of(other, 'b'), hasLength(1));
    expect(store.of(source, 'khac'), isEmpty);
  });

  test('mỗi truyện giữ tối đa maxPerBook dấu, bỏ cái cũ nhất', () async {
    for (var i = 0; i <= BookmarkStore.maxPerBook; i++) {
      await store.add(source, 'b', _mark(at: i, paragraph: i));
    }
    final marks = store.of(source, 'b');
    expect(marks, hasLength(BookmarkStore.maxPerBook));
    expect(marks.any((m) => m.createdAt == 0), isFalse);
  });

  test('snippet gọn khoảng trắng và cắt bớt khi quá dài', () {
    expect(Bookmark.snippetOf('  a \n  b  '), 'a b');
    final long = Bookmark.snippetOf('x' * 500);
    expect(long.length, Bookmark.snippetLength + 1);
    expect(long.endsWith('…'), isTrue);
  });

  test('prefs hỏng -> rỗng chứ không sập', () async {
    SharedPreferences.setMockInitialValues({'reader_bookmarks': '[1,2'});
    final broken = (await Prefs.load()).bookmarks;
    expect(broken.of(source, 'b'), isEmpty);
  });
}
