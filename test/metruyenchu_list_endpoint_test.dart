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
        return http.Response(
          '{"data":[]}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('không lọc -> book/latest (khớp web truyen-moi)', () async {
    await backend.fetchStories(filter: const StoryFilter());

    expect(calls.single.path, endsWith('/book/latest'));
    expect(calls.single.queryParameters, {'limit': '20', 'page': '1'});
  });

  test('lọc trạng thái -> book kèm status', () async {
    await backend.fetchStories(
      filter: const StoryFilter(status: StatusFilter.completed),
    );

    expect(calls.single.path, endsWith('/book'));
    expect(calls.single.queryParameters['status'], 'COMPLETED');
  });

  test('chọn "Truyện mới" -> book (createdAt) dù không lọc gì', () async {
    await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.newest),
    );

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

  test('dải "Cùng tác giả" -> book?author=<ObjectId>', () async {
    await backend.fetchStoriesByAuthor('6a69d31614c2b63e9a3e2b16');

    expect(calls.single.path, endsWith('/book'));
    // `authorId` / `authorSlug` bị server làm ngơ -> phải là `author`.
    expect(calls.single.queryParameters['author'], '6a69d31614c2b63e9a3e2b16');
    expect(calls.single.queryParameters['limit'], '20');
  });

  test('không có id tác giả / không có người đăng -> không gọi mạng', () async {
    expect(await backend.fetchStoriesByAuthor(''), isEmpty);
    // Payload nguồn này không có người đăng -> giữ mặc định rỗng của lớp cha.
    expect(await backend.fetchStoriesByUploader('bất kỳ'), isEmpty);
    expect(calls, isEmpty);
  });

  test('map author._id thành authorId để dựng dải gợi ý', () async {
    backend.dispose();
    backend = MetruyenChuBackend(
      client: MockClient((req) async {
        calls.add(req.url);
        return http.Response(
          '{"data":{"_id":"b1","name":"Truyện","lastChapter":3,'
          '"author":{"_id":"a1","name":"Dạ Hành Thư Sinh"}}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final story = await backend.fetchStoryDetail('b1');

    expect(story.authorId, 'a1');
    expect(story.author, 'Dạ Hành Thư Sinh');
    // Nguồn không có người đăng -> dải "Cùng đăng bởi" phải ẩn.
    expect(story.uploader, isNull);
  });
}
