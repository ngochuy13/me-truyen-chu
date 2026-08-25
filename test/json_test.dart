import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/json.dart';

/// Mọi mapper đều đi qua đây, nên các kiểu "lệch chuẩn" mà server hay trả
/// (số dưới dạng chuỗi, ảnh lúc chuỗi lúc mảng object) phải nuốt được hết.
void main() {
  test('text: trim, null -> giá trị thay thế', () {
    expect(Json.text('  a  '), 'a');
    expect(Json.text(null), '');
    expect(Json.text('', or: 'trống'), 'trống');
    expect(Json.text(12), '12');
  });

  test('integer / decimal: nhận cả số lẫn chuỗi số', () {
    expect(Json.integer(5), 5);
    expect(Json.integer('7'), 7);
    expect(Json.integer(3.9), 3);
    expect(Json.integer('x', or: -1), -1);
    expect(Json.decimal('8.5'), 8.5);
    expect(Json.decimal(null), 0);
  });

  test('flag: true / "true" / 1', () {
    expect(Json.flag(true), isTrue);
    expect(Json.flag('True'), isTrue);
    expect(Json.flag(1), isTrue);
    expect(Json.flag(0), isFalse);
    expect(Json.flag(null), isFalse);
  });

  test('objects / list: bỏ qua phần tử lạ thay vì ném lỗi', () {
    final raw = [
      {'n': 1},
      'rác',
      null,
      {'n': 2},
    ];
    expect(Json.objects(raw).length, 2);
    expect(Json.list(raw, (m) => Json.integer(m['n'])), [1, 2]);
    expect(Json.objects('không phải list'), isEmpty);
  });

  test('httpUrl: chuỗi, {url}, mảng của cả hai', () {
    expect(Json.httpUrl('https://a/b.jpg'), 'https://a/b.jpg');
    expect(Json.httpUrl({'url': 'https://c/d.jpg'}), 'https://c/d.jpg');
    expect(
      Json.httpUrl([
        '/relative',
        {'url': 'https://e/f.jpg'},
      ]),
      'https://e/f.jpg',
    );
    expect(Json.httpUrl('/chi-co-duong-dan'), isNull);
    expect(Json.httpUrl(null), isNull);
  });

  test('date: chuỗi hỏng -> null chứ không ném lỗi', () {
    expect(Json.date('2026-07-22T03:48:55.110Z'), isNotNull);
    expect(Json.date('hôm qua'), isNull);
    expect(Json.date(null), isNull);
  });
}
