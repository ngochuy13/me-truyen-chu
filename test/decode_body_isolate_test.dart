import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// `SourceHttp.decodeBody` — JSON decode body lớn chạy trong isolate riêng (không
/// nghẽn frame UI), body nhỏ decode ngay tại chỗ. Hai con đường phải trả đúng
/// cùng một cấu trúc.
void main() {
  group('SourceHttp.decodeBody — JSON rời main isolate khi payload lớn', () {
    late MetruyenCvBackend backend;

    setUp(() => backend = MetruyenCvBackend());
    tearDown(() => backend.dispose());

    test('body nhỏ (< ngưỡng) decode ngay, trả đúng map', () async {
      final res = http.Response(
        json.encode({'a': 1, 'b': 'x'}),
        200,
        headers: {'content-type': 'application/json'},
      );
      expect(await backend.decodeBody(res), {'a': 1, 'b': 'x'});
    });

    test(
      'body lớn (>= ngưỡng) decode trong isolate, trả đúng cấu trúc',
      () async {
        final big = {
          'items': List.generate(1000, (i) => {'id': i, 'name': 'truyen $i'}),
        };
        final res = http.Response(
          json.encode(big),
          200,
          headers: {'content-type': 'application/json'},
        );
        // Phải đạt ngưỡng mới đi vào nhánh Isolate.run.
        expect(res.bodyBytes.length, greaterThanOrEqualTo(16 * 1024));
        final decoded = await backend.decodeBody(res) as Map<String, dynamic>;
        final items = decoded['items'] as List;
        expect(items, hasLength(1000));
        expect(items.first['name'], 'truyen 0');
        expect(items.last['name'], 'truyen 999');
      },
    );

    test('body không phải JSON -> trả null', () async {
      final res = http.Response('<html></html>', 200);
      expect(await backend.decodeBody(res), isNull);
    });
  });
}
