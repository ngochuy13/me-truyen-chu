import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyentv/truyentv_backend.dart';
import 'package:metruyen_moi/services/sources/truyentv/truyentv_site.dart';

void main() {
  late TruyenTvBackend backend;
  final calls = <Uri>[];

  const bookPage = '''
<h3 class="title" id="comic_name" data-comic_slug="den-sang-nguoi-ben-canh">Đèn Sáng Người Bên Cạnh</h3>
<div class="text-success item-value">Full</div>
<div id="chapter-content"><div><p>Đoạn 1.</p></div><div class="clear"></div></div>
''';

  final chaptersJson = jsonEncode({
    'data': [
      {
        'chapter_id': 11,
        'chapter_name': 'Chương 2',
        'chapter_num': '2',
        'chapter_slug': 'chuong-2',
        'index': 2,
      },
      {
        'chapter_id': 10,
        'chapter_name': 'Chương 1',
        'chapter_num': '1',
        'chapter_slug': 'chuong-1',
        'index': 1,
      },
    ],
  });

  setUp(() {
    calls.clear();
    backend = TruyenTvBackend(
      site: kTruyenTvSite,
      client: MockClient((req) async {
        calls.add(req.url);
        if (req.url.path == '/chapter-list') {
          return http.Response(
            chaptersJson,
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          bookPage,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  String path() => calls.last.path;

  test('mỗi kiểu sắp xếp là một path riêng, phân trang bằng ?page=', () async {
    await backend.fetchStories(filter: const StoryFilter());
    expect(path(), '/the-loai/tat-ca/truyen-moi.html');
    expect(calls.last.queryParameters, {'page': '1'});

    calls.clear();
    await backend.fetchStories(
      filter: const StoryFilter(sort: SortOption.mostRead),
      page: 3,
    );
    expect(path(), '/the-loai/tat-ca/truyen-hot.html');
    expect(calls.last.queryParameters, {'page': '3'});

    // Mọi kiểu khai trong capabilities phải có path thật (tránh hứa suông).
    for (final sort in kTruyenTvSource.capabilities.sorts) {
      expect(kTruyenTvSite.lists, contains(sort), reason: sort.name);
    }
  });

  test('chọn thể loại -> /the-loai/{slug}.html', () async {
    await backend.fetchStories(
      filter: const StoryFilter(
        category: Category(id: 'hien-dai', name: 'Hiện đại', slug: ''),
      ),
    );

    expect(path(), '/the-loai/hien-dai.html');
  });

  test('tìm kiếm -> /tim-kiem?tukhoa=...', () async {
    await backend.searchStories('tu tien', page: 2);

    expect(path(), '/tim-kiem');
    expect(calls.last.queryParameters, {'tukhoa': 'tu tien', 'page': '2'});
  });

  test('từ khoá rỗng -> không gọi mạng', () async {
    expect(await backend.searchStories('   '), isEmpty);
    expect(calls, isEmpty);
  });

  test('chi tiết / chương / danh sách chương ghép đúng URL', () async {
    await backend.fetchStoryDetail('den-sang-nguoi-ben-canh');
    expect(path(), '/den-sang-nguoi-ben-canh.html');

    calls.clear();
    await backend.fetchChapterContent('den-sang-nguoi-ben-canh/chuong-5');
    expect(path(), '/den-sang-nguoi-ben-canh/chuong-5');

    calls.clear();
    final chapters = await backend.fetchChapters('den-sang-nguoi-ben-canh');
    expect(path(), '/chapter-list');
    expect(calls.last.queryParameters, {
      'comic_slug': 'den-sang-nguoi-ben-canh',
    });
    // Endpoint trả giảm dần; backend phải sắp tăng dần theo số chương.
    expect(chapters.map((c) => c.index).toList(), [1, 2]);
    expect(chapters.first.id, 'den-sang-nguoi-ben-canh/chuong-1');
    expect(chapters.first.name, 'Chương 1');
  });

  test('nguồn đọc chay: không tài khoản, không BXH, không đồng bộ', () async {
    await expectLater(
      backend.login('a@b.c', 'x'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(backend.fetchAccount(), throwsA(isA<ApiException>()));
    expect(await backend.fetchRanking(type: LeaderboardType.overall), isEmpty);
    expect(await backend.fetchReadings(), isEmpty);
    expect(await backend.fetchBookProgress('a'), isNull);
    expect(calls, isEmpty); // không cái nào chạm mạng
  });

  test('cùng tác giả / cùng đăng bởi -> rỗng (nguồn không có)', () async {
    expect(await backend.fetchStoriesByAuthor('x'), isEmpty);
    expect(await backend.fetchStoriesByUploader('y'), isEmpty);
    expect(calls, isEmpty);
  });
}
