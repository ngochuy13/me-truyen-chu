import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/services/epub/epub_builder.dart';
import 'package:metruyen_moi/services/epub/epub_manifest.dart';
import 'package:metruyen_moi/services/epub/epub_store.dart';

EpubManifest _manifest() =>
    EpubManifest(
      source: 'metruyencv',
      bookId: 'b1',
      title: 'Truyện Thử & <Kiểm>',
      author: 'Tác giả',
    )..mergeChapters(const [
      Chapter(
        id: 'c1',
        name: 'Mở đầu',
        index: 1,
        wordCount: 0,
        viewCount: 0,
        isLocked: false,
      ),
      Chapter(
        id: 'c2',
        name: 'Tiếp theo',
        index: 2,
        wordCount: 0,
        viewCount: 0,
        isLocked: false,
      ),
      Chapter(
        id: 'c3',
        name: 'Chưa tải',
        index: 3,
        wordCount: 0,
        viewCount: 0,
        isLocked: false,
      ),
    ]);

void main() {
  test('build() dựng epub hợp lệ: mimetype không nén & là mục đầu', () {
    final m = _manifest();
    m.chapters[0].downloaded = true;
    final bodies = {
      1: EpubBuilder.chapterXhtml(
        title: 'Mở đầu',
        paragraphs: const ['Một đoạn.'],
      ),
    };

    final bytes = EpubBuilder.build(
      manifest: m,
      chapters: bodies,
      modified: DateTime.utc(2026, 1, 1),
    );

    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.first.name, 'mimetype');
    expect(
      utf8.decode(archive.findFile('mimetype')!.content),
      'application/epub+zip',
    );
    expect(archive.findFile('META-INF/container.xml'), isNotNull);
    expect(archive.findFile('OEBPS/content.opf'), isNotNull);
    // Chỉ chương đã tải mới nằm trong epub.
    expect(archive.findFile('OEBPS/text/chap-000001.xhtml'), isNotNull);
    expect(archive.findFile('OEBPS/text/chap-000002.xhtml'), isNull);
    // Tiêu đề có ký tự đặc biệt phải được escape trong OPF.
    final opf = utf8.decode(archive.findFile('OEBPS/content.opf')!.content);
    expect(opf.contains('&amp;'), isTrue);
    expect(opf.contains('&lt;Kiểm&gt;'), isTrue);
  });

  test('parseParagraphs là phép nghịch của chapterXhtml (đọc offline)', () {
    const paras = ['Đoạn <một> & "hai".', "Đoạn 'ba'.", 'Đoạn bốn.'];
    final xhtml = EpubBuilder.chapterXhtml(title: 'T & <b>', paragraphs: paras);
    expect(EpubBuilder.parseParagraphs(xhtml), paras);
  });

  test(
    'store round-trip: ghi rồi load lại giữ đúng trạng thái đã tải',
    () async {
      final m = _manifest();
      m.chapters[0].downloaded = true;
      m.chapters[1].downloaded = true;
      m.chapters[2].locked = true;
      final bodies = {
        1: EpubBuilder.chapterXhtml(title: 'Mở đầu', paragraphs: const ['A']),
        2: EpubBuilder.chapterXhtml(
          title: 'Tiếp theo',
          paragraphs: const ['B'],
        ),
      };
      final bytes = EpubBuilder.build(
        manifest: m,
        chapters: bodies,
        modified: DateTime.utc(2026),
      );

      final dir = await Directory.systemTemp.createTemp('epub_test');
      addTearDown(() => dir.delete(recursive: true));
      const store = EpubStore();
      final file = store.epubFile(dir, m.title, m.bookId);
      await store.write(file, bytes);

      final loaded = await store.load(file);
      expect(loaded, isNotNull);
      expect(loaded!.manifest.totalCount, 3);
      expect(loaded.manifest.doneCount, 2);
      expect(loaded.chapters.keys.toList()..sort(), [1, 2]);
      // Chương 3 bị khoá -> không còn pending, coi như đã xử lý xong.
      expect(loaded.manifest.hasPending, isFalse);
      // Tên file an toàn (bỏ ký tự cấm), đuôi .epub.
      expect(file.path.endsWith('.epub'), isTrue);
      expect(file.path.contains('<'), isFalse);
    },
  );
}
