import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/models/chapter.dart';
import 'package:metruyen_moi/models/chapter_content.dart';
import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/novel_backend.dart';
import 'package:metruyen_moi/services/source/novel_source.dart';
import 'package:metruyen_moi/services/source/source_capabilities.dart';

/// Backend giả dùng chung cho test: khai đúng vài hàm bài test quan tâm, phần
/// còn lại ném [UnimplementedError] để gọi nhầm là lộ ra ngay.
///
/// Gom về một chỗ vì [NovelBackend] có gần hai chục phương thức bắt buộc —
/// mỗi bài test tự chép một bản là mỗi lần thêm phương thức mới lại phải sửa
/// năm file.
class FakeBackend extends NovelBackend {
  FakeBackend({
    this.onAccount,
    this.onStories,
    this.onSearch,
    this.onDetail,
    this.onRefresh,
    this.onCategories,
    this.onReadings,
    this.onLogin,
  });

  final Future<AppUser> Function()? onAccount;
  final Future<List<Story>> Function(StoryFilter filter, int page)? onStories;
  final Future<List<Story>> Function(String keyword, int page)? onSearch;
  final Future<Story> Function(String id)? onDetail;
  final Future<bool> Function()? onRefresh;
  final Future<List<Category>> Function()? onCategories;
  final Future<List<Reading>> Function(int page)? onReadings;

  /// Đăng nhập email + mật khẩu; chạy xong không ném là coi như máy chủ nhận
  /// và phát một token giả.
  final Future<void> Function(String email, String password)? onLogin;

  @override
  Future<AppUser> fetchAccount() =>
      onAccount?.call() ?? (throw UnimplementedError());

  @override
  Future<bool> refreshExpiredToken() =>
      onRefresh?.call() ?? Future.value(false);

  @override
  Future<List<Story>> fetchStories({
    required StoryFilter filter,
    int page = 1,
  }) => onStories?.call(filter, page) ?? (throw UnimplementedError());

  @override
  Future<List<Story>> searchStories(String keyword, {int page = 1}) =>
      onSearch?.call(keyword, page) ?? (throw UnimplementedError());

  @override
  Future<Story> fetchStoryDetail(String id) =>
      onDetail?.call(id) ?? (throw UnimplementedError());

  @override
  Future<List<Category>> fetchCategories() =>
      onCategories?.call() ?? (throw UnimplementedError());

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
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  }) => throw UnimplementedError();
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
  Future<void> login(String email, String password) async {
    final handler = onLogin;
    if (handler == null) throw UnimplementedError();
    await handler(email, password);
    authToken = 'tok-$email';
  }

  @override
  Future<void> register(String email, String password) =>
      throw UnimplementedError();
  @override
  Future<void> trackReading(String b, String c, int i) =>
      throw UnimplementedError();
  @override
  Future<List<Reading>> fetchReadings({int page = 1}) =>
      onReadings?.call(page) ?? (throw UnimplementedError());
  @override
  Future<Reading?> fetchBookProgress(String bookId) =>
      throw UnimplementedError();
}

/// Một [NovelSource] trỏ vào [FakeBackend] do [build] dựng.
NovelSource fakeSource({
  required String id,
  String? label,
  FakeBackend Function()? build,
  SourceCapabilities capabilities = const SourceCapabilities(),
}) => NovelSource(
  id: id,
  label: label ?? id,
  host: '$id.test',
  description: '',
  capabilities: capabilities,
  build: build ?? FakeBackend.new,
);

/// Truyện tối thiểu đủ để so khớp và render.
Story fakeStory(String name, {String? id, String author = 'Tác giả A'}) =>
    Story(
      id: id ?? name,
      name: name,
      slug: '',
      synopsis: '',
      author: author,
      statusName: '',
      latestIndex: 1,
      poster: const Poster(),
    );
