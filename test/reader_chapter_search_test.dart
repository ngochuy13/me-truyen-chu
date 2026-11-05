import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/pages/reader/reader_chapter_search.dart';

ChapterNavItem _c(int n, [String name = '']) =>
    ChapterNavItem(id: 'id$n', number: n, isLocked: false, name: name);

void main() {
  final nav = [
    _c(1, 'Khởi đầu'),
    _c(12, 'Đại Chiến Thiên Hạ'),
    _c(120, 'Trở về'),
    _c(212, 'Thiên hạ đệ nhất'),
  ];

  test('ô tìm rỗng -> nguyên mục lục', () {
    expect(searchChapters(nav, '  '), same(nav));
  });

  test('gõ số: chương đúng số lên đầu, rồi các số có chứa nó', () {
    final ids = searchChapters(nav, '12').map((c) => c.number);
    expect(ids, [12, 120, 212]);
  });

  test('gõ chữ: khớp tên không phân biệt dấu, hoa/thường', () {
    final ids = searchChapters(nav, 'thien ha').map((c) => c.number);
    expect(ids, [12, 212]);
  });

  test('Enter với một số có trong mục lục -> đúng chương đó', () {
    expect(chapterByNumber(nav, ' 120 ')?.id, 'id120');
    expect(chapterByNumber(nav, '999'), isNull);
    expect(chapterByNumber(nav, 'abc'), isNull);
  });
}
