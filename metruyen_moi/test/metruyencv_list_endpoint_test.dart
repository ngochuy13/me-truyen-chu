import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// Home phải gọi `books` **kèm `filter[state]=published`** — app chính thức
/// luôn lọc truyện đã xuất bản. Thiếu nó thì danh sách lòi cả truyện nháp/ẩn
/// nên không khớp app iPhone (đã đối chiếu trực tiếp trên API thật).
void main() {
  late List<Uri> calls;
  late MetruyenCvBackend backend;

  setUp(() {
    calls = [];
    backend = MetruyenCvBackend(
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

  test('home không lọc -> books kèm filter[state]=published', () async {
    await backend.fetchStories(filter: const StoryFilter());

    final q = calls.single.queryParameters;
    expect(calls.single.path, endsWith('/books'));
    expect(q['filter[state]'], 'published');
    expect(q['sort'], '-new_chap_at');
    // Chưa chọn gì thì không kèm lọc trạng thái / thể loại / giới.
    expect(q.containsKey('filter[status]'), isFalse);
    expect(q.containsKey('filter[genres.id]'), isFalse);
    expect(q.containsKey('filter[gender]'), isFalse);
  });

  test('mỗi kiểu sắp xếp gửi đúng khoá sort của backend', () async {
    const expected = {
      SortOption.latest: '-new_chap_at',
      SortOption.newest: '-published_at',
      SortOption.mostRead: '-view_count',
      SortOption.weeklyRead: '-meta.view_week',
      SortOption.topRated: '-review_score',
      SortOption.mostCommented: '-comment_count',
    };
    for (final e in expected.entries) {
      calls.clear();
      await backend.fetchStories(filter: StoryFilter(sort: e.key));
      expect(calls.single.queryParameters['sort'], e.value, reason: '${e.key}');
    }
    // Khai thiếu một kiểu là lộ ra ngay ở đây, không im lặng rơi về mặc định.
    expect(expected.keys, containsAll(SortOption.values));
  });

  test('tìm kiếm dùng books + filter[keyword], KHÔNG dùng books/search',
      () async {
    await backend.searchStories('tu tien');

    final q = calls.single.queryParameters;
    expect(calls.single.path, endsWith('/books'));
    expect(q['filter[keyword]'], 'tu tien');
    expect(q['filter[state]'], 'published');
    expect(q['limit'], '20');
  });

  test('thể loại bóc từ books/options (map lồng theo nhóm nam/nữ)', () async {
    backend.dispose();
    backend = MetruyenCvBackend(
      client: MockClient((req) async {
        calls.add(req.url);
        return http.Response(
          '{"data":{"sort":{},"include":{},"filter":{"genres":'
          '{"1":{"filter":"genres.id","data":{"2":"Tiên Hiệp","3":"Huyền Huyễn"}},'
          '"2":{"filter":"genres.id","data":{"10":"Hiện Đại Ngôn Tình"}}}}}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final cats = await backend.fetchCategories();

    expect(calls.single.path, endsWith('/books/options'));
    expect(cats.map((c) => '${c.id}:${c.name}'),
        ['2:Tiên Hiệp', '3:Huyền Huyễn', '10:Hiện Đại Ngôn Tình']);
  });

  test('lọc trạng thái / thể loại vẫn giữ filter[state]=published', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        status: StatusFilter.completed,
        category: Category(id: '42', name: 'Tiên hiệp', slug: 'tien-hiep'),
      ),
    );

    final q = calls.single.queryParameters;
    expect(q['filter[state]'], 'published');
    expect(q['filter[status]'], '2'); // completed
    expect(q['filter[genres.id]'], '42');
  });
}
