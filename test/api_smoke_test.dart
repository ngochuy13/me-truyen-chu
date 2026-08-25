import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';

/// Smoke test chạm cả HAI backend thật qua facade — xác minh browse + giải mã
/// chương sau khi tách nguồn. Cần mạng.
void main() {
  for (final source in SourceRegistry.all) {
    group('[${source.label}]', () {
      final api = MeTruyenApi(source: source);

      test('browse -> detail -> chapters -> content', () async {
        final stories = await api.fetchStories(filter: const StoryFilter());
        expect(stories, isNotEmpty, reason: 'danh sách truyện rỗng');
        final s = stories.first;
        // ignore: avoid_print
        print(
          '[${source.label}] BOOK: ${s.name} | id=${s.id} | ${s.latestIndex} ch',
        );

        // Một số truyện bị chặn quyền ở endpoint chi tiết (premium/restricted);
        // app xử lý graceful nên chỉ log, không fail.
        try {
          final detail = await api.fetchStoryDetail(s.id);
          expect(detail.id, s.id);
        } on ApiException catch (e) {
          // ignore: avoid_print
          print('[${source.label}] detail bị chặn (ok): ${e.message}');
        }

        final chapters = await api.fetchChapters(s.id);
        expect(chapters, isNotEmpty, reason: 'danh sách chương rỗng');

        final content = await api.fetchChapterContent(chapters.first.id);
        expect(content.paragraphs, isNotEmpty, reason: 'nội dung rỗng');
        // ignore: avoid_print
        print(
          '[${source.label}] CH: ${content.name} | ${content.paragraphs.length} đoạn'
          ' | next=${content.nextId ?? "-"} | "${content.paragraphs.first.substring(0, content.paragraphs.first.length.clamp(0, 40))}"',
        );
      });

      test('search + categories', () async {
        // Nguồn khai categoryFilter:false (không có thể loại SSR) thì bỏ qua
        // phần thể loại — giống guard giới bên dưới.
        if (source.capabilities.categoryFilter) {
          final cats = await api.fetchCategories();
          expect(cats, isNotEmpty, reason: 'thể loại rỗng');
          // ignore: avoid_print
          print('[${source.label}] categories=${cats.length}');
        }
        final found = await api.searchStories('tu tien');
        // ignore: avoid_print
        print('[${source.label}] search "tu tien"=${found.length}');
      });

      test('mọi kiểu sắp xếp nguồn khai đều trả danh sách thật', () async {
        for (final sort in source.capabilities.sorts) {
          final list = await api.fetchStories(filter: StoryFilter(sort: sort));
          expect(list, isNotEmpty, reason: 'sắp xếp "${sort.label}" rỗng');
          // ignore: avoid_print
          print('[${source.label}] ${sort.label}: ${list.first.name}');
        }
      });

      /// Hai dải ở trang chi tiết. Nguồn không map `authorId`/`uploader` — và
      /// cả truyện metruyencv không gắn tác giả (`author: null`, khá nhiều) —
      /// thì UI ẩn dải đó, nên ở đây chỉ kiểm dải nào thật sự có id.
      test('cùng tác giả / cùng đăng bởi', () async {
        final stories = await api.fetchStories(filter: const StoryFilter());
        final detail = await api.fetchStoryDetail(stories.first.id);
        final uploader = detail.uploader;
        if (detail.authorId.isEmpty && uploader == null) {
          // ignore: avoid_print
          print('[${source.label}] không có id tác giả/người đăng — bỏ qua');
          return;
        }

        // Giữ guardrail "gọi đúng nguồn": list parse ra phải không rỗng.
        // KHÔNG assert containment: trang tác giả của site có thể thiếu truyện
        // đang xem (dữ liệu rời rạc — kiểm trên truyenhoan.com thấy vài đầu lạc
        // tác giả, vài link chết). Nên thiếu chỉ là cảnh báo chứ không fail.
        for (final block in [
          if (detail.authorId.isNotEmpty)
            ('cùng tác giả', api.fetchStoriesByAuthor(detail.authorId)),
          if (uploader != null)
            (
              'cùng đăng bởi ${uploader.name}',
              api.fetchStoriesByUploader(uploader.id),
            ),
        ]) {
          final list = await block.$2;
          final ids = list.map((s) => s.id).toList();
          if (!ids.contains(detail.id)) {
            // ignore: avoid_print
            print(
              '[${source.label}] ${block.$1}: KHÔNG chứa truyện đang xem'
              ' (${detail.id}) — site thiếu dữ liệu, ${list.length} kết quả',
            );
          } else {
            // ignore: avoid_print
            print('[${source.label}] ${block.$1}=${list.length}');
          }
          expect(list, isNotEmpty, reason: '${block.$1} rỗng — gọi sai nguồn?');
        }
      });

      test('lọc giới (chỉ backend hỗ trợ)', () async {
        if (!api.can.genderFilter) return;
        final nam = await api.fetchStories(
          filter: const StoryFilter(sex: SexFilter.male),
        );
        final nu = await api.fetchStories(
          filter: const StoryFilter(sex: SexFilter.female),
        );
        expect(nam, isNotEmpty, reason: 'truyện nam rỗng');
        // ignore: avoid_print
        print('[${source.label}] gender nam=${nam.length} nữ=${nu.length}');
      });

      tearDownAll(api.dispose);
    });
  }
}
