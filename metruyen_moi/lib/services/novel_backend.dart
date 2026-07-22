import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'api_types.dart';

/// Giao diện chung cho một nguồn truyện. Mỗi backend (metruyenchu / lonoapp)
/// hiện thực đủ các phương thức này, trả về cùng bộ model để UI dùng chung.
abstract class NovelBackend {
  /// Phiên đăng nhập hiện tại (Bearer token). `refreshToken` có thể rỗng với
  /// backend không dùng refresh (vd Laravel Sanctum).
  String? authToken;
  String? refreshToken;
  String? userId;

  /// Gọi khi token được làm mới -> lớp gọi lưu lại phiên.
  void Function(String token, String refreshToken, String userId)?
      onSessionRefreshed;

  bool get isAuthenticated => authToken != null && userId != null;

  /// Backend có hỗ trợ đăng ký ngay trong app không.
  bool get supportsRegister;

  /// Backend có hỗ trợ lọc theo giới (truyện nam/nữ) không.
  bool get supportsGenderFilter => false;

  // -------- Truyện --------
  Future<List<Story>> fetchStories({required StoryFilter filter, int page = 1});
  Future<List<Story>> searchStories(String keyword, {int page = 1});
  Future<List<Story>> fetchRanking({required LeaderboardType type, int page = 1});
  Future<Story> fetchStoryDetail(String id);
  Future<List<Category>> fetchCategories();

  // -------- Chương --------
  Future<List<Chapter>> fetchChapters(String bookId, {int page = 1});
  Future<List<ChapterNavItem>> fetchChapterSelectList(String bookId);
  Future<ChapterContent> fetchChapterContent(String id);

  // -------- Tài khoản / đọc --------
  Future<void> login(String email, String password);
  Future<void> register(String email, String password);
  void restoreSession({
    required String token,
    required String refreshToken,
    required String userId,
  });
  Future<AppUser> fetchAccount();
  /// Ghi nhận đang đọc chương [chapterIndex] (số thứ tự chương, 1-based) của
  /// [bookId]. Backend metruyenchu **bắt buộc** có số chương thì mới đánh dấu
  /// là đã đọc — thiếu nó danh sách "Đang đọc" sẽ rỗng.
  Future<void> trackReading(String bookId, String chapterId, int chapterIndex);
  Future<List<Reading>> fetchReadings({int page = 1});
  Future<Reading?> fetchBookProgress(String bookId);

  void dispose();
}
