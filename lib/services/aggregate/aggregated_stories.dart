import '../metruyen_api.dart';
import 'multi_source_feed.dart';
import 'source_api_pool.dart';
import 'source_filter.dart';

/// Mặt tiền dựng dòng chảy truyện **đa nguồn** cho từng màn hình.
///
/// Màn hình chỉ nói "cho tôi danh sách theo bộ lọc này" / "tìm từ khoá này" —
/// chuyện nguồn nào tham gia, dịch bộ lọc ra sao, gộp bản trùng thế nào nằm
/// hết ở đây và ở [MultiSourceFeed].
class AggregatedStories {
  AggregatedStories({
    required this.pool,
    required this.sources,
    required this.preferred,
  });

  final SourceApiPool pool;

  /// Các nguồn đang bật (`Prefs.activeSources`).
  final List<NovelSource> sources;

  /// Nguồn đang đăng nhập — ưu tiên làm bản đại diện của thẻ gộp, để truyện mở
  /// ra là nguồn ghi được tiến độ đọc lên máy chủ.
  final NovelSource? preferred;

  static const _resolver = SourceFilterResolver();

  /// Danh sách truyện của trang chủ, gom mọi nguồn đang bật.
  MultiSourceFeed listing(StoryFilter filter) => MultiSourceFeed(
    pool: pool,
    sources: sources,
    preferred: preferred,
    // Chỉ sắp theo ngày khi người dùng đang xem "Mới cập nhật"; các kiểu sắp
    // xếp khác (đọc nhiều, đánh giá cao) mà bị đảo theo ngày là hỏng đúng thứ
    // họ vừa chọn.
    sortByDate: filter.sort == SortOption.latest,
    load: (api, page) async {
      final resolved = await _resolver.resolve(api, filter);
      if (resolved == null) return null;
      return api.fetchStories(filter: resolved, page: page);
    },
  );

  /// Tìm kiếm gom mọi nguồn đang bật **có hỗ trợ tìm** — nguồn không tìm được
  /// bị loại ngay từ đầu thay vì bỏ cuộc giữa chừng, để con số "gom từ N nguồn"
  /// nói đúng sự thật.
  MultiSourceFeed search(String keyword) => MultiSourceFeed(
    pool: pool,
    sources: [
      for (final s in sources)
        if (s.capabilities.search) s,
    ],
    preferred: preferred,
    load: (api, page) => api.searchStories(keyword, page: page),
  );
}
