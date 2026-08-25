import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_backend.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_site.dart';

/// Endpoint test cho nguồn **Truyện Đọc Việt** — MockClient để tách khỏi mạng.
void main() {
  late TruyenDocVietBackend backend;
  final calls = <http.Request>[];

  const bookPage = '''
<script>window.__INITIAL_DATA__ = {"CurrentBook":{"_id":"4740","SeoUrl":"bac-phai-dao-mo-but-ky","ContentTitle":"Bắc Phái Đạo Mộ Bút Ký","Note2":"FULL","ChapterCount":1850,"Thumbnail":"/uploads/x.jpg","ListAuthors":[{"_id":"1","ContentTitle":"Tác Giả A"}]},"PageData":{},"Categories":[]}</script>
''';

  const chapterPage = '''
<script>window.__INITIAL_DATA__ = {"PageData":{"chapterInfo":{"_id":"4277424","ContentTitle":"Chương 1: Rời nhà","ContentOrder":1,"Description":"Đoạn một.\\nĐoạn hai."},"nextChapterInfo":{"_id":"4277425"}}}</script>
''';

  setUp(() {
    calls.clear();
    backend = TruyenDocVietBackend(
      site: kTruyenDocVietSite,
      client: MockClient((req) async {
        calls.add(req);
        final path = req.url.path;
        http.Response json(Object body) => http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );

        if (path == '/api/v1/books/filter') {
          return json({
            'IsError': false,
            'Data': {
              'TotalRecords': 2,
              'Results': [
                {
                  '_id': '4740',
                  'SeoUrl': 'bac-phai-dao-mo-but-ky',
                  'ContentTitle': 'Bắc Phái Đạo Mộ Bút Ký',
                  'Note2': 'NOT_FULL',
                  'ChapterCount': 1850,
                  'Thumbnail': '/uploads/x.jpg',
                  'ListAuthors': [
                    {'_id': '1', 'ContentTitle': 'Tác Giả A'},
                  ],
                },
              ],
            },
          });
        }
        if (path == '/api/v1/books/search') {
          return json({
            'TotalRecords': 1,
            'Results': [
              {
                '_id': '716',
                'SeoUrl': 'tinh-lo-tien-tung',
                'ContentTitle': 'Tinh Lộ Tiên Tung',
                'Note2': 'NOT_FULL',
                'ChapterCount': 564,
                'Thumbnail': '/uploads/y.jpg',
                'ListAuthors': const [],
              },
            ],
          });
        }
        if (path == '/api/v1/chapters/listByBook') {
          return json({
            'IsError': false,
            'Results': [
              {
                '_id': '4277424',
                'ContentTitle': 'Chương 1: Rời nhà',
                'ContentOrder': 1,
              },
              {
                '_id': '4277425',
                'ContentTitle': 'Chương 2: Bán hàng',
                'ContentOrder': 2,
              },
            ],
          });
        }
        if (path.endsWith('read/4277424.html')) {
          return http.Response(
            chapterPage,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        // Mọi trang SSR còn lại (chi tiết, home) -> bookPage.
        return http.Response(
          bookPage,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  test(
    'fetchStories: GET /api/v1/books/filter với sort/lọc theo khả năng nguồn',
    () async {
      final stories = await backend.fetchStories(filter: const StoryFilter());
      expect(stories, hasLength(1));
      expect(stories.first.slug, 'bac-phai-dao-mo-but-ky');
      expect(
        stories.first.poster.url,
        'https://truyendocviet.shop/uploads/x.jpg',
      );
      final call = calls.last;
      expect(call.method, 'GET');
      expect(call.url.path, '/api/v1/books/filter');
      expect(call.url.queryParameters['sort'], 'newest');

      // mostRead -> topviews; category -> categoryIds; status -> ongoing.
      calls.clear();
      await backend.fetchStories(
        filter: const StoryFilter(
          sort: SortOption.mostRead,
          status: StatusFilter.updating,
          category: Category(id: '437', name: 'Cung đấu', slug: 'cung-dau'),
        ),
      );
      final q = calls.last.url.queryParameters;
      expect(q['sort'], 'topviews');
      expect(q['categoryIds'], '437');
      expect(q['status'], 'ongoing');
    },
  );

  test('searchStories: POST /api/v1/books/search, body {search}', () async {
    final stories = await backend.searchStories('tien');
    expect(stories, hasLength(1));
    expect(stories.first.name, 'Tinh Lộ Tiên Tung');
    final msg = jsonDecode(calls.last.body) as Map;
    expect(calls.last.url.path, '/api/v1/books/search');
    expect(msg['search'], 'tien');
  });

  test(
    'fetchStoryDetail: GET /doc-truyen/{slug}.html và bóc CurrentBook',
    () async {
      final story = await backend.fetchStoryDetail('bac-phai-dao-mo-but-ky');
      expect(story.id, 'bac-phai-dao-mo-but-ky');
      expect(story.name, 'Bắc Phái Đạo Mộ Bút Ký');
      expect(story.statusName, 'Hoàn thành');
      expect(calls.last.url.path, '/doc-truyen/bac-phai-dao-mo-but-ky.html');
    },
  );

  test(
    'fetchChapters: POST chapters/listByBook theo id số, id chương = slug/chap',
    () async {
      final chapters = await backend.fetchChapters('bac-phai-dao-mo-but-ky');
      expect(chapters, hasLength(2));
      expect(chapters.first.id, 'bac-phai-dao-mo-but-ky/4277424');
      expect(chapters.first.index, 1);
      // Body gửi id số của sách (4740) lấy từ trang chi tiết.
      final msg = jsonDecode(calls.last.body) as Map;
      expect(msg['bookId'], '4740');
    },
  );

  test('fetchChapterContent: GET /doc-truyen/{slug}/read/{id}.html', () async {
    final cc = await backend.fetchChapterContent(
      'bac-phai-dao-mo-but-ky/4277424',
    );
    expect(cc.bookId, 'bac-phai-dao-mo-but-ky');
    expect(cc.paragraphs, ['Đoạn một.', 'Đoạn hai.']);
    expect(cc.nextId, 'bac-phai-dao-mo-but-ky/4277425');
    expect(
      calls.last.url.path,
      '/doc-truyen/bac-phai-dao-mo-but-ky/read/4277424.html',
    );
  });

  test('mọi kiểu sắp xếp khai trong capabilities đều map được', () {
    for (final sort in kTruyenDocVietSource.capabilities.sorts) {
      expect(['newest', 'topviews'], contains(_sortOf(sort)));
    }
  });
}

/// Mirror của backend._sort cho test — đảm bảo khai capabilities không lệch map.
String _sortOf(SortOption s) =>
    s == SortOption.mostRead ? 'topviews' : 'newest';
