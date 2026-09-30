import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyendichspace/truyendichspace_backend.dart';
import 'package:metruyen_moi/services/sources/truyendichspace/truyendichspace_site.dart';

/// Endpoint test cho nguồn **TruyenDichAI** (`truyendich.space`) — Next.js trên
/// JSON API. Fixture cắt gọn từ response thật (đã cào 2026-09-30): danh sách/
/// chi tiết/chương/tìm kiếm/thể loại là JSON, nội dung chương là trang HTML.
void main() {
  late TruyenDichSpaceBackend backend;
  late List<Uri> requests;

  // `/api/explore`: envelope `{total, page, size, items}`; mục danh sách có
  // `description: null`, giới thiệu nằm trong `editions[].description`.
  const explore = '''
{"total":16916,"page":1,"size":24,"items":[
 {"id":12738,"title":"Hữu Đế Tộc Bối Cảnh Hoàn Khai Quải, Ngã Vô Địch Liễu!","slug":"huu-de-toc-boi-canh-hoan-khai-quai-nga-vo-dich-lieu","image_url":"/anh-bia/huu-de-toc-boi-canh-hoan-khai-quai-nga-vo-dich-lieu-12738.webp?v=1790782995","status":"ongoing","author":"Bất Thái Dũng Cảm","view":22410,"has_ai":true,"latest_chapter_number":2258,"updated_at":"2026-09-30T15:43:15","description":null,
  "editions":[{"id":17302,"edition_name":"ai","first_chapter_slug":"1","description":"【 Sảng văn + vô địch 】 đế tộc giận dữ, phù thi tỷ vạn bên trong!"}]},
 {"id":1168,"title":"Chưởng Môn Tiên Lộ","slug":"chuong-mon-tien-lo","image_url":"/anh-bia/chuong-mon-tien-lo-1168.webp?v=1760045460","status":"completed","author":"Thục Sơn Đao Khách","view":2579,"has_ai":true,"latest_chapter_number":4352,"updated_at":"2025-10-09T21:31:00","description":null,"editions":[]}
]}''';

  // `/api/novels/search`: cùng envelope, bản `translate` giới thiệu bằng HTML.
  const search = '''
{"total":1717,"page":1,"size":24,"items":[
 {"id":4609,"title":"Tiên Y","slug":"tien-y","image_url":"/anh-bia/tien-y-4609.webp","status":"completed","author":"Ngũ Chí","view":15,"has_ai":false,"latest_chapter_number":721,"updated_at":null,"description":null,
  "editions":[{"id":4666,"edition_name":"translate","first_chapter_slug":"1","description":"<p><strong>Người ấy, là vị giáo y</strong><br/>Hắn, là vị y thuật</p>"}]}
]}''';

  const categories = '''
[{"id":1,"name":"Tiên Hiệp","slug":"tien-hiep"},{"id":2,"name":"Huyền Huyễn","slug":"huyen-huyen"},{"id":5,"name":"Kiếm Hiệp","slug":"kiem-hiep"}]''';

  // `/api/novels/{slug}`: chi tiết có `description` HTML + `categories` +
  // `author_rel` (slug tác giả).
  const detail = '''
{"id":1168,"title":"Chưởng Môn Tiên Lộ","slug":"chuong-mon-tien-lo","image_url":"/anh-bia/chuong-mon-tien-lo-1168.webp?v=1760045460","status":"completed","author":"Thục Sơn Đao Khách","view":2579,"has_ai":true,"latest_chapter_number":4352,"updated_at":"2025-10-09T21:31:00",
 "description":"<p>Đoán xem ai là người nông dân bỗng dưng lên mây?</p>\\n<p>Đây là câu chuyện của một người xuyên việt.</p>",
 "categories":[{"id":1,"name":"Tiên Hiệp","slug":"tien-hiep"}],
 "author_rel":{"id":1042,"name":"Thục Sơn Đao Khách","slug":"thuc-son-dao-khach","description":null},
 "editions":[{"id":1169,"edition_name":"convert","first_chapter_slug":"1","description":"Đoán xem"}]}''';

  // `/api/novels/{slug}/chapters?page=1&size=200` — `total` nhỏ cho gọn.
  const chaptersPage1 = '''
{"total":3,"page":1,"size":200,"items":[
 {"id":9096770,"chapter_number":1,"title":"Tranh Vị","status":"COMPLETED","update_time":"2026-04-18T05:39:01.989364"},
 {"id":9096772,"chapter_number":2,"title":"Chưởng Môn Ký Sự Sách","status":"COMPLETED","update_time":"2026-04-18T05:39:12.459501"},
 {"id":9096802,"chapter_number":3,"title":"","status":"COMPLETED","update_time":"2026-04-18T05:46:31.044890"}
]}''';
  const chaptersEmpty = '{"total":3,"page":2,"size":200,"items":[]}';

  const author = '''
{"id":1042,"name":"Thục Sơn Đao Khách","slug":"thuc-son-dao-khach","description":null,"novels":[
 {"id":1168,"title":"Chưởng Môn Tiên Lộ","slug":"chuong-mon-tien-lo","image_url":"/anh-bia/chuong-mon-tien-lo-1168.webp","status":"completed","author":"Thục Sơn Đao Khách","latest_chapter_number":4352}
]}''';

  // Trang đọc chương: breadcrumb `span[itemProp=name]` + `h1[itemProp=name]`,
  // chữ trong `#original-content-tab` bọc `<content>`, script quảng cáo, và
  // payload RSC escape mang `prev/next_chapter_number`.
  const chapterPage = r'''
<html><head><title>Chương 5 - Chưởng Môn Tiên Lộ | TruyenDichAI</title></head><body>
<nav><span class="sr-only" itemProp="name">Trang chủ</span><span itemProp="name">Chưởng Môn Tiên Lộ</span></nav>
<article><header class="relative mb-12 text-center"><p class="text-xs">Chương <!-- -->5</p><h1 class="text-3xl md:text-5xl font-black" itemProp="name">Tế Tự</h1></header><section class="prose-novel font-modern" style="font-size:20px;line-height:1.8" itemProp="text"><div id="original-content-tab" class="transition duration-700 ease-in-out " style="display:block"><p><content></p><p>Mạnh Chương cũng là người nghĩ là làm.</p><script>window.ads=1</script><p>Thái Ất Môn chỉ là một môn phái nhỏ &amp; nghèo.</p><p>&quot;Chưởng môn. . .&quot;</p><p></content></p></div></section></article>
<nav class="max-w-screen-md"><a data-loader-edition="ai" href="/doc-truyen/chuong-mon-tien-lo/chuong-4">Chương 4</a><a data-loader-edition="ai" href="/doc-truyen/ai/chuong-mon-tien-lo/chuong-6">Chương 6</a></nav>
<script>self.__next_f.push([1,"{\"content\":\"$23\",\"edition_name\":\"ai\",\"prev_chapter_number\":4,\"next_chapter_number\":6,\"is_raw\":false,\"next2_chapter_number\":7}"])</script>
</body></html>''';

  // Chương cuối: `next_chapter_number: null`.
  const lastChapterPage = r'''
<html><body><h1 class="text-3xl" itemProp="name">Đại Kết Cục</h1><section itemProp="text"><div id="original-content-tab" style="display:block"><p>Hết truyện.</p></div></section>
<script>self.__next_f.push([1,"{\"prev_chapter_number\":4351,\"next_chapter_number\":null}"])</script></body></html>''';

  http.Response json(String body) => http.Response.bytes(
    utf8.encode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
  http.Response html(String body) => http.Response.bytes(
    utf8.encode(body),
    200,
    headers: {'content-type': 'text/html; charset=utf-8'},
  );

  setUp(() {
    requests = [];
    backend = TruyenDichSpaceBackend(
      site: kTruyenDichSpaceSite,
      client: MockClient((req) async {
        requests.add(req.url);
        final p = req.url.path;
        final q = req.url.queryParameters;
        return switch (p) {
          '/api/explore' => json(explore),
          '/api/novels/search' => json(search),
          '/api/categories' => json(categories),
          '/api/novels/chuong-mon-tien-lo' => json(detail),
          '/api/novels/chuong-mon-tien-lo/chapters' => json(
            q['page'] == '1' ? chaptersPage1 : chaptersEmpty,
          ),
          '/api/authors/thuc-son-dao-khach' => json(author),
          '/doc-truyen/chuong-mon-tien-lo/chuong-5' => html(chapterPage),
          '/doc-truyen/chuong-mon-tien-lo/chuong-4352' => html(lastChapterPage),
          _ => http.Response('{"detail":"Not Found"}', 404),
        };
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyendich-space'));
  });

  test('source id & capabilities', () {
    expect(kTruyenDichSpaceSource.id, 'truyendich-space');
    expect(kTruyenDichSpaceSource.label, 'TruyenDichAI');
    final can = kTruyenDichSpaceSource.capabilities;
    expect(can.sorts, [
      SortOption.latest,
      SortOption.newest,
      SortOption.mostRead,
    ]);
    expect(can.search && can.categoryFilter && can.statusFilter, isTrue);
    expect(can.register || can.readingSync || can.ranking, isFalse);
  });

  test('browse maps cards & builds explore query', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, hasLength(2));
    final first = stories.first;
    expect(first.id, 'huu-de-toc-boi-canh-hoan-khai-quai-nga-vo-dich-lieu');
    expect(first.name, startsWith('Hữu Đế Tộc'));
    expect(first.author, 'Bất Thái Dũng Cảm');
    expect(first.statusName, 'Đang ra');
    expect(first.chapterCount, 2258);
    expect(first.viewCount, 22410);
    expect(first.poster.url, startsWith('https://truyendich.space/anh-bia/'));
    // Giới thiệu mục danh sách lấy từ `editions[].description`.
    expect(first.synopsis, contains('đế tộc giận dữ'));
    expect(stories.last.statusName, 'Hoàn thành');
    expect(requests.last.queryParameters, {
      'page': '1',
      'size': '24',
      'sort': 'updated',
    });

    await backend.fetchStories(
      filter: const StoryFilter(
        sort: SortOption.mostRead,
        status: StatusFilter.completed,
        category: Category(
          id: 'kiem-hiep',
          name: 'Kiếm Hiệp',
          slug: 'kiem-hiep',
        ),
      ),
      page: 3,
    );
    expect(requests.last.queryParameters, {
      'page': '3',
      'size': '24',
      'sort': 'view',
      'status': 'completed',
      'category': 'kiem-hiep',
    });
  });

  test('search hits /api/novels/search, blank keyword skips network', () async {
    final found = await backend.searchStories(' tien ', page: 2);
    expect(found.single.id, 'tien-y');
    expect(found.single.synopsis, 'Người ấy, là vị giáo y\nHắn, là vị y thuật');
    expect(requests.last.queryParameters, {
      'q': 'tien',
      'page': '2',
      'size': '24',
    });

    requests.clear();
    expect(await backend.searchStories('  '), isEmpty);
    expect(requests, isEmpty);
  });

  test('categories use slug as id', () async {
    final cats = await backend.fetchCategories();
    expect(cats.map((c) => c.id), ['tien-hiep', 'huyen-huyen', 'kiem-hiep']);
    expect(cats.last.name, 'Kiếm Hiệp');
  });

  test('detail -> author -> paged chapters -> select list', () async {
    final story = await backend.fetchStoryDetail('chuong-mon-tien-lo');
    expect(story.name, 'Chưởng Môn Tiên Lộ');
    expect(story.authorId, 'thuc-son-dao-khach');
    expect(story.genres, ['Tiên Hiệp']);
    expect(story.chapterCount, 4352);
    expect(story.synopsis, contains('người nông dân'));
    expect(story.synopsis, contains('\nĐây là câu chuyện'));

    final byAuthor = await backend.fetchStoriesByAuthor(story.authorId);
    expect(byAuthor.single.id, 'chuong-mon-tien-lo');
    expect(
      await backend.fetchStoriesByAuthor(story.authorId, page: 2),
      isEmpty,
    );

    final chapters = await backend.fetchChapters(story.id);
    expect(chapters, hasLength(3));
    expect(chapters.first.id, 'chuong-mon-tien-lo/chuong-1');
    expect(chapters.first.name, 'Chương 1: Tranh Vị');
    expect(chapters.last.name, 'Chương 3');
    expect(requests.last.queryParameters, {'page': '1', 'size': '200'});
    // Trang vượt tổng -> rỗng, trang chi tiết tự dừng.
    expect(await backend.fetchChapters(story.id, page: 2), isEmpty);

    final nav = await backend.fetchChapterSelectList(story.id);
    expect(nav.map((c) => c.number), [1, 2, 3]);
    expect(nav[1].name, 'Chương 2: Chưởng Môn Ký Sự Sách');
  });

  test('missing novel surfaces ApiException', () async {
    await expectLater(
      backend.fetchStoryDetail('khong-ton-tai'),
      throwsA(isA<ApiException>()),
    );
  });

  test('chapter content read from HTML page, clean + neighbours', () async {
    final c = await backend.fetchChapterContent('chuong-mon-tien-lo/chuong-5');
    expect(c.bookId, 'chuong-mon-tien-lo');
    expect(c.index, 5);
    expect(c.name, 'Chương 5: Tế Tự');
    expect(c.paragraphs, [
      'Mạnh Chương cũng là người nghĩ là làm.',
      'Thái Ất Môn chỉ là một môn phái nhỏ & nghèo.',
      '"Chưởng môn. . ."',
    ]);
    expect(c.prevId, 'chuong-mon-tien-lo/chuong-4');
    expect(c.nextId, 'chuong-mon-tien-lo/chuong-6');

    final last = await backend.fetchChapterContent(
      'chuong-mon-tien-lo/chuong-4352',
    );
    expect(last.name, 'Chương 4352: Đại Kết Cục');
    expect(last.prevId, 'chuong-mon-tien-lo/chuong-4351');
    expect(last.nextId, isNull);

    await expectLater(
      backend.fetchChapterContent('chuong-mon-tien-lo/chuong-9'),
      throwsA(isA<ApiException>()),
    );
  });
}
