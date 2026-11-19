import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/khotruyenchu/khotruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/khotruyenchu/khotruyenchu_site.dart';

/// khotruyenchu.fun — REST API WordPress (term `bo_truyen` = truyện, post =
/// chương) + vài khối HTML cho bìa/tác giả. Fixture cắt từ response thật
/// `2026-11-19`.
void main() {
  const home = '''
<a class="ktc-rank-thumb" href="https://khotruyenchu.fun/truyen/cao-vo-ki-nguyen/"><img data-lazyloaded="1" src="data:image/gif;base64,R0lGODdhAQABAPAAAMPDwwAAACwAAAAAAQABAAACAkQBADs=" data-src="https://khotruyenchu.fun/wp-content/uploads/2026/01/Cao-Vo-Ki-Nguyen-Anh-bia-150x150.webp" alt="Cao Võ Kỉ Nguyên" loading="lazy" decoding="async"></a>
<h2 class="section-title"><span>⚡ Truyện mới cập nhật</span></h2></div><div class="latest-stories-list"><a href="https://khotruyenchu.fun/truyen/cuu-quan-te-thien/" class="story-list-item">  <div class="story-thumb-fixed"><img data-lazyloaded="1" src="data:image/gif;base64,R0lGODdhAQABAPAAAMPDwwAAACwAAAAAAQABAAACAkQBADs=" data-src="https://khotruyenchu.fun/wp-content/uploads/2026/10/Cuu-Quan-Te-Thien-225x300.jpeg" alt="Cửu Quân Tề Thiên" class="story-thumb-img" loading="lazy" decoding="async"><noscript><img src="https://khotruyenchu.fun/wp-content/uploads/2026/10/Cuu-Quan-Te-Thien-225x300.jpeg" alt="Cửu Quân Tề Thiên" class="story-thumb-img" loading="lazy" decoding="async"></noscript></div>  <div class="story-list-content">    <h3 class="story-list-title">Cửu Quân Tề Thiên</h3>    <div class="story-list-author">✍️ Phong Lăng Thiên Hạ</div>    <div class="story-list-time">⏱️ 17 giây trước</div>  </div></a></div>
<h2>Tủ truyện</h2>
''';

  final terms = jsonEncode([
    {
      'id': 163,
      'count': 843,
      'description': 'Con hắc long bay lên từ vùng biển sâu Nam Dương&#8230;',
      'name': 'Cao Võ Kỉ Nguyên',
      'slug': 'cao-vo-ki-nguyen',
    },
    {
      'id': 201,
      'count': 118,
      'description': '',
      'name': 'Cửu Quân Tề Thiên',
      'slug': 'cuu-quan-te-thien',
    },
  ]);

  const storyPage = '''
<img width="600" height="800" data-src="https://khotruyenchu.fun/wp-content/uploads/2026/01/Cao-Vo-Ki-Nguyen-Anh-bia.webp" class="attachment-medium_large size-medium_large wp-post-image" alt="" decoding="async" />
<div class="truyen-info">
                <h1 class="truyen-title">Cao Võ Kỉ Nguyên</h1>
                <div class="truyen-meta">
                    <span>👤 Tác giả: <strong><a href="https://khotruyenchu.fun/tac-gia/?tg=Phong+Ti%C3%AAn" style="color: #e74c3c; text-decoration: none;">Phong Tiên</a></strong></span>
                    <span>🏷️ Thể loại: <strong><a href="https://khotruyenchu.fun/the-loai/he-thong/" style="color: #e74c3c; text-decoration: none;">Hệ thống</a></strong></span>
''';

  /// Trang chương: tiêu đề chương 80 gõ nhầm thành "Chương 29" như site thật.
  final chapterList = jsonEncode([
    {
      'slug': 'chuong-1-ly-nguyen',
      'title': {'rendered': 'Chương 1: Lý Nguyên'},
    },
    {
      'slug': 'chuong-2-the-chat-cap-6-5',
      'title': {'rendered': 'Chương 2: Thể chất cấp 6.5'},
    },
    {
      'slug': 'chuong-29-2',
      'title': {'rendered': 'Chương 29'},
    },
  ]);

  final post = jsonEncode([
    {
      'slug': 'chuong-2-the-chat-cap-6-5',
      'title': {'rendered': 'Chương 2: Thể chất cấp 6.5'},
      'content': {
        'rendered':
            '<p>“Lần này sao lại theo số học đảo ngược?” Chu Khải co cổ lại.<br />'
            'Hắn vốn tưởng mình sẽ kiểm tra cuối cùng.<br />\n'
            'Kết quả lại đảo ngược&#8230;</p>\n',
      },
    },
  ]);

  final calls = <Uri>[];
  late KhoTruyenChuBackend backend;

  http.Response respond(String body, {bool json = false}) =>
      http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {
          'content-type': json
              ? 'application/json; charset=UTF-8'
              : 'text/html; charset=UTF-8',
        },
      );

  setUp(() {
    calls.clear();
    backend = KhoTruyenChuBackend(
      site: kKhoTruyenChuSite,
      client: MockClient((req) async {
        calls.add(req.url);
        final q = req.url.queryParameters;
        return switch (req.url.path) {
          '/wp-json/wp/v2/bo_truyen' => respond(terms, json: true),
          '/wp-json/wp/v2/posts' when q.containsKey('slug') => respond(
            post,
            json: true,
          ),
          '/wp-json/wp/v2/posts' => respond(chapterList, json: true),
          '/truyen/cao-vo-ki-nguyen/' => respond(storyPage),
          _ => respond(home),
        };
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('danh sách: "mới cập nhật" lên đầu, bìa gom từ trang chủ', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());

    expect(stories.map((s) => s.id), ['cuu-quan-te-thien', 'cao-vo-ki-nguyen']);
    expect(stories.first.author, 'Phong Lăng Thiên Hạ');
    expect(stories.first.chapterCount, 118);
    expect(
      stories.last.poster.url,
      'https://khotruyenchu.fun/wp-content/uploads/2026/01/Cao-Vo-Ki-Nguyen-Anh-bia-150x150.webp',
    );
    expect(
      stories.last.synopsis,
      'Con hắc long bay lên từ vùng biển sâu Nam Dương…',
    );
  });

  test(
    'danh sách: cả kho trong một lượt, trang 2 rỗng không gọi mạng',
    () async {
      final more = await backend.fetchStories(
        filter: const StoryFilter(),
        page: 2,
      );
      expect(more, isEmpty);
      expect(calls, isEmpty);
    },
  );

  test('chi tiết: tên/bìa/tác giả/thể loại từ HTML, số chương từ API', () async {
    final story = await backend.fetchStoryDetail('cao-vo-ki-nguyen');

    expect(story.name, 'Cao Võ Kỉ Nguyên');
    expect(story.author, 'Phong Tiên');
    expect(story.genres, ['Hệ thống']);
    expect(story.chapterCount, 843);
    expect(
      story.poster.url,
      'https://khotruyenchu.fun/wp-content/uploads/2026/01/Cao-Vo-Ki-Nguyen-Anh-bia.webp',
    );
  });

  test('chương: gọi posts?bo_truyen={id}, số chương theo vị trí', () async {
    final chapters = await backend.fetchChapters('cao-vo-ki-nguyen');

    final postsCall = calls.firstWhere((u) => u.path.endsWith('/posts'));
    expect(postsCall.queryParameters['bo_truyen'], '163');
    expect(postsCall.queryParameters['order'], 'asc');
    expect(
      chapters.map((c) => c.id).first,
      'cao-vo-ki-nguyen/chuong-1-ly-nguyen',
    );
    // Chương thứ 3 tên "Chương 29" (site gõ nhầm) vẫn mang số 3.
    expect(chapters.map((c) => c.index), [1, 2, 3]);
    expect(chapters.last.name, 'Chương 29');
  });

  test(
    'chương: quá trang cuối (843 chương = 9 trang) -> rỗng, không gọi posts',
    () async {
      final none = await backend.fetchChapters('cao-vo-ki-nguyen', page: 10);

      expect(none, isEmpty);
      expect(calls.where((u) => u.path.endsWith('/posts')), isEmpty);
    },
  );

  test('nội dung: tách đoạn theo <br />, số chương lấy từ mục lục', () async {
    await backend.fetchChapters('cao-vo-ki-nguyen');
    final content = await backend.fetchChapterContent(
      'cao-vo-ki-nguyen/chuong-2-the-chat-cap-6-5',
    );

    expect(calls.last.queryParameters['slug'], 'chuong-2-the-chat-cap-6-5');
    expect(content.name, 'Chương 2: Thể chất cấp 6.5');
    expect(content.index, 2);
    expect(content.bookId, 'cao-vo-ki-nguyen');
    expect(content.paragraphs, [
      '“Lần này sao lại theo số học đảo ngược?” Chu Khải co cổ lại.',
      'Hắn vốn tưởng mình sẽ kiểm tra cuối cùng.',
      'Kết quả lại đảo ngược…',
    ]);
  });

  test('cấu hình: API chuẩn WordPress dưới khotruyenchu.fun', () {
    expect(kKhoTruyenChuSite.baseUrl, 'https://khotruyenchu.fun');
    expect(KhoTruyenChuSite.termsPath, 'wp-json/wp/v2/bo_truyen');
    expect(kKhoTruyenChuSite.bookPath('x'), 'truyen/x/');
  });
}
