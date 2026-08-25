import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/mtruyen/mtruyen_backend.dart';
import 'package:metruyen_moi/services/sources/mtruyen/mtruyen_site.dart';

void main() {
  late MtruyenBackend backend;
  final calls = <Uri>[];

  // Trang danh sách: thẻ `<a class="group block bg-white ...">` chứa tên,
  // ảnh /_next/image, trạng thái, số chương.
  const listPage = '''
<html><body>
<a class="group block bg-white rounded-lg border" href="/truyen/tiengao-than-thoai">
  <img src="/_next/image?url=%2Fcovers%2Ftiengao.jpg" />
  <h3 class="font-medium text-sm">Tiếng Gọi Thần Thoại</h3>
  <p class="text-xs text-gray-500 mt-1 truncate">Tác Giả A</p>
  <span>Đang ra </span><span>214 </span><span>214 <!-- --> chương</span>
  <span class="text-[10px] px-1.5 py-0.5 bg-gray-100 text-gray-500 rounded">Huyền Huyễn</span>
  <span class="text-[10px] px-1.5 py-0.5 bg-gray-100 text-gray-500 rounded">Tiên Hiệp</span>
</a>
<a class="group block bg-white rounded-lg border" href="/truyen/cau-chuyen-la">
  <img src="/_next/image?url=%2Fcovers%2Flathing.jpg" />
  <h3 class="font-medium text-sm">Câu Chuyện Lạ</h3>
  <p class="text-xs text-gray-500 mt-1 truncate">Tác Giả B</p>
  <span>Hoàn thành </span><span>99 <!-- --> chương</span>
</a>
</body></html>
''';

  // Trang chi tiết: h1 tên + Tác giả + thể loại + trạng thái + số chương +
  // JSON-LD Book description + storyId trong RSC.
  const detailPage = '''
<html><head><title>Tiếng Gọi Thần Thoại | MTruyen</title>
<script type="application/ld+json">{"@context":"https://schema.org","@graph":[{"@type":"Book","description":"Một câu chuyện về thần thoại."}]}</script>
<script>self.__next_f.push([1,[null,{\\"storyId\\":8718}]])</script>
</head><body>
<h1>Tiếng Gọi Thần Thoại</h1>
<span>Tác giả:</span> <span class="font-medium text-gray-900">Tác Giả A</span>
<a href="/the-loai/huyen-huyen"><div>Huyền Huyễn</div></a>
<svg></svg> Đang ra </span>
<svg></svg> 214 <!-- --> chương</span>
</body></html>
''';

  // Nội dung chương: khối chapter-content.
  const contentPage = '''
<html><head><title>Chương 1 - Tiếng Gọi Thần Thoại | MTruyen</title></head>
<body>
<div class="chapter-content" role="article">
  <p>Đoạn một của chương.</p><p>Đoạn hai.</p>
</div>
</div>
</body></html>
''';

  setUp(() {
    calls.clear();
    backend = MtruyenBackend(
      site: kMtruyenSite,
      client: MockClient((req) async {
        calls.add(req.url);
        if (req.url.path.contains('/api/trpc/chapter.listByStory')) {
          final input = jsonDecode(
            Uri.decodeQueryComponent(req.url.queryParameters['input']!),
          );
          final page = (input['json'] as Map)['page'] as int;
          final start = (page - 1) * 200;
          return http.Response(
            jsonEncode({
              'result': {
                'data': {
                  'json': {
                    'items': [
                      {
                        'slug': 'chuong-${start + 1}',
                        'title': 'Chương ${start + 1}',
                        'index': start + 1,
                      },
                      {
                        'slug': 'chuong-${start + 2}',
                        'title': 'Chương ${start + 2}',
                        'index': start + 2,
                      },
                    ],
                  },
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/tat-ca') ||
            req.url.path.contains('/the-loai') ||
            req.url.path.contains('/tim-kiem') ||
            req.url.path == '/' ||
            req.url.path == '') {
          return http.Response(
            listPage,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (req.url.path.contains('/chuong-')) {
          return http.Response(
            contentPage,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response(
          detailPage,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  String path() => calls.last.path;

  test(
    'danh sách: sort thành query param, thể loại -> /the-loai/{slug}',
    () async {
      await backend.fetchStories(filter: const StoryFilter());
      expect(path(), '/tat-ca');
      expect(calls.last.queryParameters['sort'], 'updated');

      calls.clear();
      await backend.fetchStories(
        filter: const StoryFilter(
          sort: SortOption.mostRead,
          status: StatusFilter.completed,
        ),
        page: 2,
      );
      expect(path(), '/tat-ca');
      expect(calls.last.queryParameters, {
        'sort': 'views',
        'page': '2',
        'status': 'completed',
      });

      calls.clear();
      await backend.fetchStories(
        filter: const StoryFilter(
          category: Category(id: 'huyen-huyen', name: 'Huyền Huyễn', slug: ''),
        ),
      );
      expect(path(), '/the-loai/huyen-huyen');
      expect(calls.last.queryParameters['sort'], 'updated');
    },
  );

  test('parse đúng từng trường của thẻ truyện', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(2));
    final s = stories.first;
    expect(s.id, 'tiengao-than-thoai');
    expect(s.name, 'Tiếng Gọi Thần Thoại');
    expect(s.author, 'Tác Giả A');
    expect(s.statusName, 'Đang ra');
    expect(s.chapterCount, 214);
    expect(s.genres, ['Huyền Huyễn', 'Tiên Hiệp']);
    expect(s.poster.url, 'https://mtruyen.net/covers/tiengao.jpg');
  });

  test('tìm kiếm -> /tim-kiem?q=...', () async {
    await backend.searchStories('thần thoại', page: 2);
    expect(path(), '/tim-kiem');
    expect(calls.last.queryParameters, {'q': 'thần thoại', 'page': '2'});
  });

  test('từ khoá rỗng -> không gọi mạng', () async {
    expect(await backend.searchStories('   '), isEmpty);
    expect(calls, isEmpty);
  });

  test('chi tiết: tên, synopsis, storyId', () async {
    final story = await backend.fetchStoryDetail('tiengao-than-thoai');
    expect(story.name, 'Tiếng Gọi Thần Thoại');
    expect(story.author, 'Tác Giả A');
    expect(story.synopsis, 'Một câu chuyện về thần thoại.');
    expect(story.genres, ['Huyền Huyễn']);
  });

  test('danh sách chương qua tRPC, id thành {slug}/chuong-{n}', () async {
    final chapters = await backend.fetchChapters('tiengao-than-thoai');
    // Lần gọi tRPC phải có — trước nó là gọi chi tiết để lấy storyId.
    final trpc = calls.firstWhere(
      (u) => u.path.contains('/api/trpc/chapter.listByStory'),
    );
    final input = jsonDecode(
      Uri.decodeQueryComponent(trpc.queryParameters['input']!),
    );
    expect((input['json'] as Map)['storyId'], 8718);
    expect(chapters.map((c) => c.index).toList(), [1, 2]);
    expect(chapters.first.id, 'tiengao-than-thoai/chuong-1');
    expect(chapters.first.name, 'Chương 1');
  });

  test('nội dung chương', () async {
    final c = await backend.fetchChapterContent('tiengao-than-thoai/chuong-1');
    expect(c.bookId, 'tiengao-than-thoai');
    expect(c.paragraphs, ['Đoạn một của chương.', 'Đoạn hai.']);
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
    expect(await backend.fetchStoriesByAuthor('x'), isEmpty);
    expect(calls, isEmpty);
  });
}
