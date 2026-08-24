import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/novel_backend.dart';

/// Backend giả đếm số lần `fetchChapterContent` thực sự chạm mạng.
class _FakeBackend extends NovelBackend {
  int chapterContentCalls = 0;
  int bookProgressCalls = 0;
  final List<int> delays = [];

  @override
  Future<ChapterContent> fetchChapterContent(String id) async {
    chapterContentCalls++;
    final d = Future<void>.delayed(const Duration(milliseconds: 40));
    final sw = Stopwatch()..start();
    await d;
    delays.add(sw.elapsedMilliseconds);
    return ChapterContent(
      id: id,
      bookId: 'book1',
      name: 'Chương $id',
      index: 1,
      isLocked: false,
      paragraphs: const ['đoạn 1', 'đoạn 2'],
    );
  }

  @override
  Future<List<Story>> fetchStories({required StoryFilter filter, int page = 1}) async => const [];

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) async => const [];

  @override
  Future<List<Story>> fetchRanking({required LeaderboardType type, int page = 1}) async => const [];

  @override
  Future<Story> fetchStoryDetail(String id) async => throw UnimplementedError();

  @override
  Future<List<Category>> fetchCategories() async => const [];

  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) async => const [];

  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) async => const [];

  @override
  Future<void> login(String email, String password) async {}

  @override
  Future<void> register(String email, String password) async {}

  @override
  void restoreSession({required String token, required String refreshToken, required String userId}) {}

  @override
  Future<AppUser> fetchAccount() async => throw UnimplementedError();

  @override
  Future<void> trackReading(String bookId, String chapterId, int chapterIndex) async {}

  @override
  Future<List<Reading>> fetchReadings({int page = 1}) async => const [];

  @override
  Future<Reading?> fetchBookProgress(String bookId) async {
    bookProgressCalls++;
    return Reading(
      bookId: bookId,
      chapterId: 'ch3',
      chapterIndex: 3,
      updatedAt: DateTime(2026, 1, 1),
      book: const Story(
        id: 'book1',
        name: 'Truyện 1',
        slug: 'truyen-1',
        synopsis: 'mô tả',
        author: 'Tác giả',
        statusName: 'Đang cập nhật',
        latestIndex: 3,
        poster: Poster(url: 'https://cdn/cover-1.jpg'),
      ),
    );
  }

  @override
  void dispose() {}
}

void main() {
  test('fetchChapterContent: lần mở trùng được phục vụ từ cache (0 lần chạm mạng)', () async {
    final fake = _FakeBackend();
    final api = MeTruyenApi(
      source: NovelSource(
        id: 'fake',
        label: 'Fake',
        host: 'fake',
        description: 'fake',
        build: () => fake,
      ),
    );
    addTearDown(api.dispose);

    final first = await api.fetchChapterContent('ch1');
    expect(fake.chapterContentCalls, 1, reason: 'lần đầu phải chạm mạng');

    // Lần mở trùng: phục vụ từ cache, không gọi network, ~0ms.
    final sw = Stopwatch()..start();
    final second = await api.fetchChapterContent('ch1');
    sw.stop();

    expect(fake.chapterContentCalls, 1, reason: 'lần thứ hai không được gọi mạng');
    expect(identical(first, second), isTrue, reason: 'nên trả đúng instance đã cache');
    expect(sw.elapsed, lessThan(const Duration(milliseconds: 20)),
        reason: 'cache hit phải gần 0ms (mạng giả là 40ms)');
  });

  test('fetchChapterContent: id khác vẫn phải gọi mạng (cache riêng theo id)', () async {
    final fake = _FakeBackend();
    final api = MeTruyenApi(
      source: NovelSource(
        id: 'fake',
        label: 'Fake',
        host: 'fake',
        description: 'fake',
        build: () => fake,
      ),
    );
    addTearDown(api.dispose);

    await api.fetchChapterContent('ch1');
    await api.fetchChapterContent('ch2');

    expect(fake.chapterContentCalls, 2, reason: 'mỗi chương khác nhau cần một lần mạng');
  });

  test('fetchBookProgress: lần mở trùng được phục vụ từ cache (không gọi lại mạng)', () async {
    final fake = _FakeBackend();
    final api = MeTruyenApi(
      source: NovelSource(
        id: 'fake',
        label: 'Fake',
        host: 'fake',
        description: 'fake',
        build: () => fake,
      ),
    );
    addTearDown(api.dispose);
    // Kích hoạt nhánh đồng bộ máy chủ (readingSync=true + đã đăng nhập) để
    // đo cache phía remote.
    api.authToken = 't';
    api.userId = 'u';

    final first = await api.fetchBookProgress('book1');
    expect(first, isNotNull);
    expect(fake.bookProgressCalls, 1, reason: 'lần đầu phải gọi mạng');

    await api.fetchBookProgress('book1');
    expect(
      fake.bookProgressCalls,
      1,
      reason: 'lần thứ hai phục vụ từ cache, không gọi mạng',
    );
  });
}
