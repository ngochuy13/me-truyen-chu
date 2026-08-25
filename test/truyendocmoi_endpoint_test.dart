import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/truyendocmoi/truyendocmoi_backend.dart';
import 'package:metruyen_moi/services/sources/truyendocmoi/truyendocmoi_site.dart';

/// Endpoint test cho nguồn **TruyenDocMoi** (`truyendocmoi.com`) — WordPress +
/// theme `sottheme`, render server thuần.
void main() {
  late TruyenDocMoiBackend backend;

  const homePage = '''
<html><body>
<a href="https://truyendocmoi.com/truyen/vuong-phi-dung-sac-lam-dao/" class="lg:col-span-1 block relative rounded-2xl overflow-hidden h-[380px]">
<img src="https://truyendocmoi.com/wp-content/uploads/2026/06/cover.jpg" alt="Vương Phi Dùng Sắc Làm Đao" class="w-full h-full object-cover">
<h2 class="text-xl sm:text-2xl lg:text-3xl font-black mb-1.5 tracking-tight"> Vương Phi Dùng Sắc Làm Đao </h2>
<div class="flex items-center gap-2 mb-3"><span class="w-5 h-0.5 bg-accent-orange"></span><p class="text-xs text-gray-300 font-medium">Đang cập nhật</p></div>
</a>
</body></html>
''';

  const catPage = '''
<html><body>
<a href="https://truyendocmoi.com/truyen/sep-tong-bi-toi-lam-cho-phat-dien/" class="group bg-white rounded-2xl p-2.5 shadow-card">
<img src="https://truyendocmoi.com/wp-content/uploads/2026/01/sep.jpg" alt="Sếp Tổng Bị Tôi Làm Cho Phát Điên" class="w-full h-full object-cover">
<h3 class="text-xs sm:text-sm font-bold text-gray-800 line-clamp-2" title="Sếp Tổng Bị Tôi Làm Cho Phát Điên"> Sếp Tổng Bị Tôi Làm Cho Phát Điên </h3>
<div class="text-[10px] text-gray-500 flex items-center justify-between mt-auto"><span class="truncate">8 chương</span><span class="text-emerald-500">Hoàn thành</span></div>
</a>
</body></html>
''';

  const detailPage = '''
<html><head><title>truyendocmoi.com - Đọc Truyện</title></head>
<body>
<h1 class="h3 fw-bold" title="Anh Dạy Tôi Phải Độc Lập">Anh Dạy Tôi Phải Độc Lập</h1>
<div class="min-w-0 text-left"><p class="text-[10px] sm:text-xs text-gray-400 uppercase tracking-wider font-semibold"> Tác giả</p><p class="text-sm sm:text-base font-bold text-gray-800 truncate" title="Đang cập nhật"> Đang cập nhật </p></div>
<div class="min-w-0 text-left"><p class="text-[10px] sm:text-xs text-gray-400 uppercase tracking-wider font-semibold"> Số Chương</p><p class="text-sm sm:text-base font-bold text-gray-800 truncate" title="7"> 7 </p></div>
<div class="min-w-0 text-left"><p class="text-[10px] sm:text-xs text-gray-400 uppercase tracking-wider font-semibold"> Tình Trạng</p><p class="text-sm sm:text-base font-bold text-gray-800 truncate" title="Hoàn thành"> Hoàn thành </p></div>
<span class="inline-block"> Thể loại: </span><div class="flex flex-wrap items-center gap-1.5 flex-1"><a href="https://truyendocmoi.com/the-loai/do-thi/" class="bg-gray-100">Đô Thị</a><a href="https://truyendocmoi.com/the-loai/ngon-tinh/" class="bg-gray-100">Ngôn Tình</a></div>
<h2 class="text-lg font-bold"><span class="w-1 h-6 bg-primary-600 rounded-full"></span> Giới thiệu truyện </h2>
<div id="story-intro-container" class="relative overflow-hidden max-h-[200px]">
<div id="story-intro-content" class="text-sm text-gray-700 leading-relaxed space-y-3 prose max-w-none"><p>Ngày kết hôn, Lục Thời Dư nói với tôi:</p><p>Một mối quan hệ tốt đẹp là hai vòng tròn độc lập.</p></div>
</div>
<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
<a href="https://truyendocmoi.com/truyen/anh-day-toi-phai-doc-lap-ly-hon-xong-lai-dien-cuong-hoi-han/chuong-1/" class="flex items-center justify-between p-3 rounded-xl hover:bg-primary-50 transition-colors group"><div class="flex items-center gap-3 min-w-0"><span class="text-xs font-bold text-primary-600 bg-primary-50 w-10 h-10 rounded-full flex items-center justify-center flex-shrink-0">1</span><span class="text-sm text-gray-700 truncate group-hover:text-primary-600 transition-colors">Chương 1</span></div></a>
<a href="https://truyendocmoi.com/truyen/anh-day-toi-phai-doc-lap-ly-hon-xong-lai-dien-cuong-hoi-han/chuong-2/" class="flex items-center justify-between p-3 rounded-xl hover:bg-primary-50 transition-colors group"><div class="flex items-center gap-3 min-w-0"><span class="text-xs font-bold text-primary-600 bg-primary-50 w-10 h-10 rounded-full flex items-center justify-center flex-shrink-0">2</span><span class="text-sm text-gray-700 truncate group-hover:text-primary-600 transition-colors">Chương 2</span></div></a>
</div>
</body></html>
''';

  const chapterPage = '''
<html><head><title>Chương 1 - truyendocmoi.com</title></head>
<body>
<div id="chapter-content" class="prose prose-lg max-w-none text-gray-800 leading-[2]">
<p>TRỜI SÁNG RỒI, ĐỪNG LƯU LUYẾN NỮA</p>
<p>Ngày kết hôn, Lục Thời Dư nói với tôi:</p>
<p>&ldquo;Một mối quan hệ tốt đẹp là hai vòng tròn độc lập.&rdquo;</p>
</div>
<a href="https://truyendocmoi.com/truyen/anh-day-toi-phai-doc-lap-ly-hon-xong-lai-dien-cuong-hoi-han/chuong-2/" class="flex items-center gap-1">Chương sau</a>
</body></html>
''';

  setUp(() {
    backend = TruyenDocMoiBackend(
      site: kTruyenDocMoiSite,
      client: MockClient((req) async {
        const html = {'content-type': 'text/html; charset=utf-8'};
        final p = req.url.path.replaceAll(RegExp(r'/$'), '');
        if (req.url.path == '/' || p.isEmpty) {
          return http.Response(homePage, 200, headers: html);
        }
        if (p == '/the-loai/ngon-tinh') {
          return http.Response(catPage, 200, headers: html);
        }
        if (p == '/truyen/vuong-phi-dung-sac-lam-dao') {
          return http.Response(homePage, 200, headers: html);
        }
        if (p.startsWith(
          '/truyen/anh-day-toi-phai-doc-lap-ly-hon-xong-lai-dien-cuong-hoi-han',
        )) {
          if (p.contains('/chuong-1')) {
            return http.Response(chapterPage, 200, headers: html);
          }
          return http.Response(detailPage, 200, headers: html);
        }
        return http.Response('<html></html>', 200, headers: html);
      }),
    );
  });

  tearDown(() => backend.dispose());

  test('registered in source registry', () {
    expect(SourceRegistry.all.map((s) => s.id), contains('truyendocmoi'));
  });

  test('browse & category read story cards', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    expect(stories, isNotEmpty);
    expect(stories.first.id, 'vuong-phi-dung-sac-lam-dao');
    expect(stories.first.name, 'Vương Phi Dùng Sắc Làm Đao');
    expect(stories.first.poster.url, contains('wp-content/uploads'));

    final cat = await backend.fetchStories(
      filter: StoryFilter(
        category: const Category(
          id: 'ngon-tinh',
          name: 'Ngôn Tình',
          slug: 'ngon-tinh',
        ),
      ),
    );
    expect(cat.first.name, contains('Sếp Tổng'));
    expect(cat.first.chapterCount, 8);
    expect(cat.first.statusName, contains('Hoàn'));
  });

  test('detail -> chapters (đầy đủ) -> content', () async {
    final detail = await backend.fetchStoryDetail(
      'anh-day-toi-phai-doc-lap-ly-hon-xong-lai-dien-cuong-hoi-han',
    );
    expect(detail.name, contains('Anh Dạy Tôi'));
    expect(detail.genres, contains('Ngôn Tình'));
    expect(detail.chapterCount, 7);
    expect(detail.synopsis, contains('vòng tròn độc lập'));

    final chapters = await backend.fetchChapters(detail.id);
    expect(chapters, isNotEmpty);
    expect(chapters.first.index, 1);
    expect(chapters.first.id, contains('/chuong-1'));
    expect(chapters.first.name, contains('Chương 1'));

    final select = await backend.fetchChapterSelectList(detail.id);
    expect(select.first.number, 1);
    expect(select.last.number, 2);

    final content = await backend.fetchChapterContent(chapters.first.id);
    expect(content.bookId, detail.id);
    expect(content.paragraphs, isNotEmpty);
    expect(content.paragraphs, hasLength(3));
    expect(content.paragraphs.first, contains('TRỜI SÁNG'));
    expect(content.nextId, contains('/chuong-2'));
  });
}
