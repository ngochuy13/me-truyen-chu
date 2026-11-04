import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/epub/epub_book_downloader.dart';
import 'package:metruyen_moi/services/epub/epub_job.dart';
import 'package:metruyen_moi/services/epub/epub_manifest.dart';
import 'package:metruyen_moi/services/epub/epub_store.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/novel_backend.dart';

/// Backend giả: danh sách chương 1..25, mỗi chương trả nội dung bất kể id khi
/// được yêu cầu. Dùng cho test tích hợp lượt tải theo cửa sổ.
class _FakeBackend extends NovelBackend {
  static const total = 25;

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async {
    if (page > 1) return const [];
    return [
      for (var i = 1; i <= total; i++)
        Chapter(
          id: 'c$i',
          name: 'Chương $i',
          index: i,
          wordCount: 0,
          viewCount: 0,
          isLocked: false,
        ),
    ];
  }

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    final n = int.tryParse(id.substring(1)) ?? 1;
    return ChapterContent(
      id: id,
      bookId: 'b1',
      name: 'Chương $n',
      index: n,
      paragraphs: ['đoạn $n'],
      isLocked: false,
    );
  }

  // Các phương thức còn lại của NovelBackend — chỉ trả rỗng để hợp đồng thoả.
  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) async => const [];

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async =>
      const [];

  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async => throw UnimplementedError();

  @override
  Future<List<Category>> fetchCategories() async => const [];

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async =>
      const [];

  @override
  Future<void> login(String email, String password) async {}

  @override
  Future<void> register(String email, String password) async {}

  @override
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) {}

  @override
  Future<AppUser> fetchAccount() async => throw UnimplementedError();

  @override
  Future<void> trackReading(
    String bookId,
    String chapterId,
    int chapterIndex,
  ) async {}

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async => const [];

  @override
  Future<Reading?> fetchBookProgress(String bookId) async => null;

  @override
  void dispose() {}
}

EpubManifest _manifest() =>
    EpubManifest(source: 'fake', bookId: 'b1', title: 'T', author: 'A');

Story _book() => const Story(
  id: 'b1',
  name: 'Truyện',
  slug: '',
  synopsis: '',
  author: 'A',
  statusName: '',
  latestIndex: 25,
  poster: Poster(),
);

EpubJob _job({int? from, int? count}) =>
    EpubJob(book: _book(), sourceId: 'fake', fromIndex: from, count: count);

void main() {
  group('EpubManifest helper theo cửa sổ', () {
    test('pendingWithin/totalWithin/doneWithin lấy đúng dải', () {
      final m = _manifest();
      for (var i = 1; i <= 10; i++) {
        m.mergeChapters([
          Chapter(
            id: 'c$i',
            name: 'C$i',
            index: i,
            wordCount: 0,
            viewCount: 0,
            isLocked: false,
          ),
        ]);
      }
      m.chapters[0].downloaded = true; // chương 1 đã tải
      m.chapters[4].locked = true; // chương 5 đang khoá

      // Dải [3, 3+4) = chương 3,4,5,6.
      expect(m.totalWithin(3, 4), 4);
      expect(m.doneWithin(3, 4), 0);
      expect(m.pendingWithin(3, 4).map((c) => c.index).toList(), [3, 4, 6]);
      // count null = tới hết.
      expect(m.totalWithin(8, null), 3); // 8,9,10
      expect(m.pendingWithin(8, null).map((c) => c.index).toList(), [8, 9, 10]);
      // từ null = toàn bộ (hành vi cũ).
      expect(m.totalWithin(null, null), 10);
      expect(m.pendingWithin(null, null).length, 8);
    });
  });

  group('EpubJobStatus theo cửa sổ', () {
    test('of(...) báo done/total đúng trong dải', () {
      final m = _manifest();
      for (var i = 1; i <= 6; i++) {
        m.mergeChapters([
          Chapter(
            id: 'c$i',
            name: 'C$i',
            index: i,
            wordCount: 0,
            viewCount: 0,
            isLocked: false,
          ),
        ]);
      }
      m.chapters[0].downloaded = true; // 1
      m.chapters[1].downloaded = true; // 2

      // Dải [1, 4): chương 1..3; đã tải 1,2 -> done 2 / total 3.
      final s = EpubJobStatus.of(
        _book(),
        EpubPhase.downloading,
        m: m,
        from: 1,
        count: 3,
      );
      expect(s.done, 2);
      expect(s.total, 3);
      // Không cửa sổ -> toàn bộ.
      expect(EpubJobStatus.of(_book(), EpubPhase.downloading, m: m).done, 2);
    });
  });

  group('Tải theo cửa sổ (tích hợp)', () {
    test('chỉ tải các chương trong dải', () async {
      final backend = _FakeBackend();
      final api = MeTruyenApi(
        source: NovelSource(
          id: 'fake',
          label: 'Fake',
          host: 'fake',
          description: 'fake',
          build: () => backend,
        ),
      );
      addTearDown(api.dispose);

      final dir = await Directory.systemTemp.createTemp('epub_range');
      addTearDown(() => dir.delete(recursive: true));

      final result = await EpubBookDownloader(
        api: api,
        dir: dir,
        isCancelled: () => false,
        hasWifi: () => true,
        onStatus: (_) {},
      ).run(_job(from: 2, count: 5)); // chương 2..6

      expect(result, EpubBookResult.done);
      final file = const EpubStore().epubFile(dir, 'Truyện', 'b1');
      final loaded = await const EpubStore().load(file);
      expect(loaded, isNotNull);
      final ids = loaded!.manifest.chapters.where((c) => c.downloaded).toList();
      expect(ids.map((c) => c.index).toList(), [2, 3, 4, 5, 6]);
      // Chương 1 và 7+ không được tải.
      expect(ids.any((c) => c.index == 1), isFalse);
      expect(loaded.chapters.keys.toList()..sort(), [2, 3, 4, 5, 6]);
    });
  });
}
