import 'package:flutter/foundation.dart' show ValueNotifier;

import '../models/app_user.dart';
import '../models/category.dart';
import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/reading.dart';
import '../models/story.dart';
import 'api_types.dart';

/// Hợp đồng chung của một nguồn truyện — gom đúng những gì **bốn màn chính**
/// cần, không hơn:
///
/// | Màn | Phương thức |
/// |-----|-------------|
/// | Danh sách (mới cập nhật + lọc) | [fetchStories], [searchStories], [fetchCategories], [fetchStoryDetail], [fetchChapters], [fetchChapterSelectList], [fetchChapterContent] |
/// | Xếp hạng | [fetchRanking] |
/// | Đang đọc | [trackReading], [fetchReadings], [fetchBookProgress] |
/// | Tài khoản | [login], [register], [restoreSession], [fetchAccount] |
///
/// Nguồn mới chỉ cần: hiện thực lớp này, viết một `SourceMapper`, khai một
/// `NovelSource` rồi thêm vào `SourceRegistry.all`. Không đụng tới `models/`
/// hay `pages/` — khả năng nào không có thì tắt cờ trong `SourceCapabilities`.
abstract class NovelBackend {
  /// Phiên đăng nhập hiện tại (Bearer token). `refreshToken` có thể rỗng với
  /// backend không dùng refresh (vd Laravel Sanctum).
  String? authToken;
  String? refreshToken;
  String? userId;

  /// Gọi khi token được làm mới -> lớp gọi lưu lại phiên.
  void Function(String token, String refreshToken, String userId)?
  onSessionRefreshed;

  /// Trạng thái nguồn còn sống — `false` khi các request mạng liên tiếp
  /// không với tới được host (đã thử hết host dự phòng). UI dùng cờ này để
  /// báo "nguồn đang lỗi" thay vì để người dùng tự đoán. Đặt lại `true`
  /// ngay request đầu tiên thành công. Sống theo instance backend nên đổi
  /// nguồn (build client mới) là tự về `true`.
  final ValueNotifier<bool> healthy = ValueNotifier(true);

  bool get isAuthenticated => authToken != null && userId != null;

  /// Làm mới token đã (sắp) hết hạn bằng [refreshToken]. `true` = đã có token
  /// mới và đã báo qua [onSessionRefreshed].
  ///
  /// Mặc định `false` vì **đa số nguồn không gia hạn được**: token Laravel
  /// Sanctum và JWT của luồng OAuth phát ra là xong, hết hạn thì chỉ còn nước
  /// đăng nhập lại. Nguồn nào có đường gia hạn (Firebase) thì ghi đè.
  ///
  /// Khai ở đây chứ không ở `SourceHttp`: cả lớp HTTP (thử lại khi gặp 401) lẫn
  /// facade (làm mới chủ động lúc mở app) đều cần gọi.
  Future<bool> refreshExpiredToken() async => false;

  // -------- Truyện --------
  Future<List<Story>> fetchStories({required StoryFilter filter, int page = 1});
  Future<List<Story>> searchStories(String keyword, {int page = 1});
  Future<List<Story>> fetchRanking({
    required LeaderboardType type,
    int page = 1,
  });
  Future<Story> fetchStoryDetail(String id);
  Future<List<Category>> fetchCategories();

  /// Hai dải gợi ý ở trang chi tiết: truyện **cùng tác giả** và truyện **cùng
  /// người đăng**. Id lấy từ [Story.authorId] / [Story.uploader] nên nguồn nào
  /// không map hai trường đó thì UI cũng chẳng gọi tới đây.
  ///
  /// Mặc định rỗng -> nguồn không có quan hệ này khỏi phải viết gì, dải tự ẩn.
  ///
  /// [page] cho màn danh sách đầy đủ (bấm tiêu đề dải). Nguồn không phân trang
  /// được thì trả rỗng từ trang 2 — trả lại trang 1 là danh sách lặp vô tận.
  Future<List<Story>> fetchStoriesByAuthor(
    String authorId, {
    int page = 1,
  }) async => const [];

  Future<List<Story>> fetchStoriesByUploader(
    String uploaderId, {
    int page = 1,
  }) async => const [];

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
