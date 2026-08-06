import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';

/// `book/latest` (mới cập nhật — giống web) bỏ qua mọi tham số lọc, còn `book`
/// (mới đăng) mới lọc được. Backend phải chọn đúng endpoint theo bộ lọc.
void main() {
  late List<Uri> calls;
  late MetruyenChuBackend backend;

  setUp(() {
    calls = [];
    backend = MetruyenChuBackend(
      client: MockClient((req) async {
        calls.add(req.url);
        return http.Response('{"data":[]}', 200,
            headers: {'content-type': 'application/json'});
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('không lọc -> book/latest (khớp web truyen-moi)', () async {
    await backend.fetchStories(filter: const StoryFilter());

    expect(calls.single.path, endsWith('/book/latest'));
    expect(calls.single.queryParameters,
        {'limit': '20', 'page': '1'});
  });

  test('lọc trạng thái -> book kèm status', () async {
    await backend.fetchStories(
        filter: const StoryFilter(status: StatusFilter.completed));

    expect(calls.single.path, endsWith('/book'));
    expect(calls.single.queryParameters['status'], 'COMPLETED');
  });

  test('chọn "Truyện mới" -> book (createdAt) dù không lọc gì', () async {
    await backend.fetchStories(
        filter: const StoryFilter(sort: SortOption.newest));

    expect(calls.single.path, endsWith('/book'));
    expect(calls.single.queryParameters, {'limit': '20', 'page': '1'});
  });

  test('lọc thể loại -> book kèm categories', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'abc123', name: 'Anime', slug: 'anime'),
      ),
    );

    expect(calls.single.path, endsWith('/book'));
    expect(calls.single.queryParameters['categories'], 'abc123');
    expect(calls.single.queryParameters.containsKey('status'), isFalse);
  });
}
