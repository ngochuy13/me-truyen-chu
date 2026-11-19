import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:metruyen_moi/services/sources/madara/madara_backend.dart';
import 'package:metruyen_moi/services/sources/madara/madara_site.dart';

/// gaumeoteam.com — Madara nhưng lệch khuôn chuẩn ở ba chỗ (fixture cắt từ
/// HTML thật `2026-11-19`, giữ nguyên xuống dòng/tab vì chính chúng gây lỗi):
/// tên chương AJAX xuống dòng sau `<li>`, link chương sau `href` đứng trước
/// `class="btn next_page"`, và chương tách phần `chuong-188-2`.
void main() {
  const ajaxChapters = '''
<ul class="main version-chap no-volumn">
\t\t\t\t\t\t\t<li class="wp-manga-chapter    ">
\t\t\t\t\t\t\t\t<a href="https://gaumeoteam.com/manga/black-swan-novel/chuong-189/">
\t\t\t\t\t\t\t\t\tChương 189\t\t\t\t\t\t\t\t</a>

\t\t\t\t\t\t\t\t\t<span class="chapter-release-date">
\t\t\t\t\t\t\t\t\t\t<i>27 Tháng 10, 2026</i>\t\t\t\t\t\t\t\t\t</span>
\t\t\t\t\t\t\t</li>
\t\t\t\t\t\t\t<li class="wp-manga-chapter    ">
\t\t\t\t\t\t\t\t<a href="https://gaumeoteam.com/manga/black-swan-novel/chuong-188-2/">
\t\t\t\t\t\t\t\t\tChương 188.2\t\t\t\t\t\t\t\t</a>

\t\t\t\t\t\t\t\t\t<span class="chapter-release-date">
\t\t\t\t\t\t\t\t\t\t<i>26 Tháng 10, 2026</i>\t\t\t\t\t\t\t\t\t</span>
\t\t\t\t\t\t\t</li>
\t\t\t\t\t\t\t<li class="wp-manga-chapter    ">
\t\t\t\t\t\t\t\t<a href="https://gaumeoteam.com/manga/black-swan-novel/chuong-188/">
\t\t\t\t\t\t\t\t\tChương 188\t\t\t\t\t\t\t\t</a>

\t\t\t\t\t\t\t\t\t<span class="chapter-release-date">
\t\t\t\t\t\t\t\t\t\t<i>25 Tháng 10, 2026</i>\t\t\t\t\t\t\t\t\t</span>
\t\t\t\t\t\t\t</li>
</ul>
''';

  const chapterPage = '''
<html><head><title>Black Swan Novel - Chương 188 - Gấu Mèo Team</title></head><body>
<div class="nav-previous "><a href="https://gaumeoteam.com/manga/black-swan-novel/chuong-187/" class="btn prev_page" title="Chương 187">Trước</a></div>
<div class="nav-next "><a href="https://gaumeoteam.com/manga/black-swan-novel/chuong-188-2/" class="btn next_page" title="Chương 188.2">Tiếp</a></div>
\t\t\t\t\t\t\t\t\t\t\t\t<h1 id="chapter-heading">Black Swan Novel - Chương 188</h1>
             <div class="reading-content">
\t\t\t\t\t\t\t\t\t\t\t\t<input type="hidden" id="wp-manga-current-chap" data-id="8807" value="chuong-188"/>
            <div class="text-left">
\t\t\t\t<p><span style="font-weight: 400">《Spin-off – Wax doll explosion academy》</span></p>
<p><span style="font-weight: 400">&lt;BLACK SWAN&gt;</span></p>
<p><span style="font-weight: 400">Anh mỉm cười trước mặt những người đã chết.</span></p>
            </div>
</div>
<div class="entry-header footer"></div>
</body></html>
''';

  final calls = <http.Request>[];
  late MadaraBackend backend;

  setUp(() {
    calls.clear();
    backend = MadaraBackend(
      site: kGauMeoTeamSite,
      client: MockClient((req) async {
        calls.add(req);
        final body = req.url.path.endsWith('/ajax/chapters/')
            ? ajaxChapters
            : chapterPage;
        return http.Response(
          body,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('cấu hình: prefix /manga/, tìm kiếm cần post_type', () {
    expect(kGauMeoTeamSite.baseUrl, 'https://gaumeoteam.com');
    expect(
      kGauMeoTeamSite.pathOf('black-swan-novel'),
      'manga/black-swan-novel/',
    );
    expect(kGauMeoTeamSite.searchNeedsPostType, isTrue);
  });

  test(
    'danh sách chương: POST ajax, tên lấy trong <a> dù xuống dòng',
    () async {
      final chapters = await backend.fetchChapters('black-swan-novel');

      expect(calls.single.method, 'POST');
      expect(
        calls.single.url.toString(),
        'https://gaumeoteam.com/manga/black-swan-novel/ajax/chapters/?t=1',
      );
      expect(chapters.map((c) => c.name), [
        'Chương 188',
        'Chương 188.2',
        'Chương 189',
      ]);
    },
  );

  test(
    'chương tách phần: 188-2 là số 188 (không phải 1882), đứng sau 188',
    () async {
      final chapters = await backend.fetchChapters('black-swan-novel');

      expect(chapters.map((c) => c.index), [188, 188, 189]);
      expect(chapters.map((c) => c.id), [
        'black-swan-novel/chuong-188',
        'black-swan-novel/chuong-188-2',
        'black-swan-novel/chuong-189',
      ]);
    },
  );

  test(
    'nội dung: tên từ chapter-heading, nav dù href đứng trước class',
    () async {
      final content = await backend.fetchChapterContent(
        'black-swan-novel/chuong-188',
      );

      expect(calls.single.url.path, '/manga/black-swan-novel/chuong-188/');
      expect(content.name, 'Chương 188');
      expect(content.index, 188);
      expect(content.prevId, 'black-swan-novel/chuong-187');
      expect(content.nextId, 'black-swan-novel/chuong-188-2');
      expect(
        content.paragraphs.first,
        '《Spin-off – Wax doll explosion academy》',
      );
      expect(content.paragraphs, hasLength(3));
    },
  );
}
