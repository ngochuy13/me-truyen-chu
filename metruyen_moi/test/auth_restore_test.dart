import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/novel_backend.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Backend giả: chỉ quan tâm `fetchAccount` trả gì.
class _FakeBackend extends NovelBackend {
  _FakeBackend(this.onAccount);

  final Future<AppUser> Function() onAccount;

  @override
  Future<AppUser> fetchAccount() => onAccount();

  @override
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  }) {
    authToken = token;
    this.refreshToken = refreshToken;
    this.userId = userId;
  }

  @override
  void dispose() {}

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) => throw UnimplementedError();
  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) => throw UnimplementedError();
  @override
  Future<Story> fetchStoryDetail(String id) => throw UnimplementedError();
  @override
  Future<List<Category>> fetchCategories() => throw UnimplementedError();
  @override
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId) =>
      throw UnimplementedError();
  @override
  Future<ChapterContent> fetchChapterContent(String id) =>
      throw UnimplementedError();
  @override
  Future<void> login(String email, String password) =>
      throw UnimplementedError();
  @override
  Future<void> register(String email, String password) =>
      throw UnimplementedError();
  @override
  Future<void> trackReading(String b, String c, int i) =>
      throw UnimplementedError();
  @override
  Future<List<Reading>> fetchReadings({int page = 1}) =>
      throw UnimplementedError();
  @override
  Future<Reading?> fetchBookProgress(String bookId) =>
      throw UnimplementedError();
}

NovelSource _sourceThatAnswers(Future<AppUser> Function() onAccount) =>
    NovelSource(
      id: 'test-src',
      label: 'Test',
      host: 'test',
      description: '',
      build: () => _FakeBackend(onAccount),
    );

const _saved = Session(token: 'tok', refreshToken: 'ref', userId: 'uid');
const _user = AppUser(
  id: 'uid',
  name: 'Ai đó',
  email: 'a@b.c',
  avatar: null,
  level: 1,
  rank: '',
  isPremium: false,
);

/// Khôi phục phiên lúc mở app **không được** xoá phiên đã lưu chỉ vì mạng
/// chập chờn — đó là lý do người dùng "tự nhiên bị đăng xuất".
void main() {
  late Prefs prefs;

  Future<AuthController> authWith(Future<AppUser> Function() onAccount) async {
    final source = _sourceThatAnswers(onAccount);
    await prefs.saveSession(source, _saved);
    final api = MeTruyenApi(source: source);
    addTearDown(api.dispose);
    return AuthController(api: api, prefs: prefs);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  test('mở app lúc mất mạng -> giữ nguyên phiên đã lưu', () async {
    final auth = await authWith(
      () async => throw const ApiException('Không kết nối được máy chủ.'),
    );

    await auth.restore();

    expect(auth.isLoggedIn, isFalse, reason: 'chưa lấy được hồ sơ');
    expect(
      prefs.session(auth.api.source),
      isNotNull,
      reason: 'mạng lỗi thì token phải còn để lát nữa thử lại',
    );
  });

  test('máy chủ 500 -> giữ nguyên phiên đã lưu', () async {
    final auth = await authWith(
      () async => throw const ApiException('Lỗi máy chủ', statusCode: 500),
    );

    await auth.restore();

    expect(prefs.session(auth.api.source), isNotNull);
  });

  test('token bị từ chối (401) -> mới xoá phiên', () async {
    final auth = await authWith(
      () async =>
          throw const ApiException('Phiên hết hạn.', statusCode: 401),
    );

    await auth.restore();

    expect(auth.isLoggedIn, isFalse);
    expect(
      prefs.session(auth.api.source),
      isNull,
      reason: 'token thật sự hỏng thì mới được xoá',
    );
  });

  test('bình thường -> đăng nhập lại được từ phiên đã lưu', () async {
    final auth = await authWith(() async => _user);

    await auth.restore();

    expect(auth.isLoggedIn, isTrue);
    expect(auth.user?.id, 'uid');
    expect(prefs.session(auth.api.source), isNotNull);
  });
}
