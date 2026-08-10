import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_backend.dart';
import 'package:metruyen_moi/services/sources/truyenfull/truyenfull_site.dart';

/// Site không nhận tham số `sort`/`page`: mỗi thứ tự là **một đường dẫn**, phân
/// trang là **đoạn `/trang-{n}/`** (`?page=` bị làm ngơ, vẫn trả trang 1) — trừ
/// tìm kiếm, chỗ đó lại là `paged=`. Sai một chỗ là app lặp lại trang 1 mãi.
void main() {
  late List<Uri> calls;
  late TruyenFullBackend backend;

  setUp(() {
    calls = [];
    backend = TruyenFullBackend(
      site: kTruyenHoanSite,
      client: MockClient((req) async {
        calls.add(req.url);
        return http.Response('<html></html>', 200);
      }),
    );
  });

  tearDown(() => backend.dispose());

  String path() => calls.single.path;

  test('mỗi kiểu sắp xếp là một trang danh sách riêng', () async {
    const expected = {
      SortOption.latest: '/truyen-moi-cap-nhat/',
      SortOption.newest: '/truyen-moi-dang/',
      SortOption.mostRead: '/truyen-hot/',
    };
    for (final e in expected.entries) {
      calls.clear();
      await backend.fetchStories(filter: StoryFilter(sort: e.key));
      expect(path(), e.value, reason: '${e.key}');
    }
    // Khai thiếu kiểu nào là lộ ngay ở đây, không im lặng rơi về mặc định.
    expect(expected.keys, containsAll(kTruyenHoanSource.capabilities.sorts));
  });

  test('phân trang bằng /trang-{n}/, không phải ?page=', () async {
    await backend.fetchStories(filter: const StoryFilter(), page: 3);

    expect(path(), '/truyen-moi-cap-nhat/trang-3/');
    expect(calls.single.queryParameters, isEmpty);
  });

  test('chọn thể loại -> /truyen-{thể loại}/hoan/', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'truyen-tien-hiep', name: 'Tiên Hiệp', slug: ''),
      ),
      page: 2,
    );

    // Trang thể loại của site chỉ có bản hoàn -> đường dẫn luôn kèm `/hoan`.
    expect(path(), '/truyen-tien-hiep/hoan/trang-2/');
  });

  test('tìm kiếm dùng tukhoa + paged', () async {
    await backend.searchStories('tu tien', page: 2);

    expect(path(), '/tim-kiem/');
    expect(calls.single.queryParameters, {'tukhoa': 'tu tien', 'paged': '2'});
  });

  test('từ khoá rỗng -> không gọi mạng', () async {
    expect(await backend.searchStories('   '), isEmpty);
    expect(calls, isEmpty);
  });

  test('chi tiết / danh sách chương / nội dung ghép đúng URL', () async {
    await backend.fetchChapters('tu-tien.19329', page: 2);
    expect(path(), '/tu-tien.19329/trang-2/');

    calls.clear();
    await backend.fetchStoriesByAuthor('dai-thua-ton-gia');
    expect(path(), '/tac-gia/dai-thua-ton-gia/');

    calls.clear();
    await expectLater(
      backend.fetchStoryDetail('tu-tien.19329'),
      // HTML rỗng = soft 404 của site -> báo lỗi thay vì trả truyện rỗng.
      throwsA(isA<ApiException>()),
    );
    expect(path(), '/tu-tien.19329/');

    calls.clear();
    await expectLater(
      backend.fetchChapterContent('tu-tien/chuong-1'),
      throwsA(isA<ApiException>()),
    );
    expect(path(), '/tu-tien/chuong-1.html');
  });

  group('truyenfull.live', () {
    late TruyenFullBackend live;

    setUp(() {
      live = TruyenFullBackend(
        site: kTruyenFullSite,
        client: MockClient((req) async {
          calls.add(req.url);
          return http.Response('<html></html>', 200);
        }),
      );
    });

    tearDown(() => live.dispose());

    test('danh sách nằm dưới /danh-sach/, thể loại dưới /the-loai/', () async {
      await live.fetchStories(filter: const StoryFilter(), page: 2);
      expect(path(), '/danh-sach/truyen-moi/trang-2/');

      calls.clear();
      await live.fetchStories(
        filter: const StoryFilter(sort: SortOption.mostRead),
      );
      expect(path(), '/danh-sach/truyen-hot/');

      calls.clear();
      await live.fetchStories(
        filter: const StoryFilter(
          category: Category(id: 'tien-hiep', name: 'Tiên Hiệp', slug: ''),
        ),
      );
      expect(path(), '/the-loai/tien-hiep/');
    });

    test('chương không có đuôi .html, tìm kiếm phân trang bằng page', () async {
      // HTML rỗng -> backend báo lỗi; ở đây chỉ quan tâm URL đã ghép đúng.
      await expectLater(
        live.fetchChapterContent('bao-to/chuong-1'),
        throwsA(isA<ApiException>()),
      );
      expect(path(), '/bao-to/chuong-1/');

      calls.clear();
      await live.searchStories('tu tien', page: 3);
      expect(calls.single.queryParameters, {'tukhoa': 'tu tien', 'page': '3'});
    });

    test('site này không có kiểu "Truyện mới"', () {
      expect(
        kTruyenFullSource.capabilities.sorts,
        [SortOption.latest, SortOption.mostRead],
      );
    });
  });

  test('nguồn đọc chay: không tài khoản, không BXH', () async {
    await expectLater(backend.login('a@b.c', 'x'), throwsA(isA<ApiException>()));
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(
      await backend.fetchRanking(type: LeaderboardType.overall),
      isEmpty,
    );
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('tu-tien.19329'), isNull);
    expect(calls, isEmpty); // không cái nào chạm mạng
  });
}
