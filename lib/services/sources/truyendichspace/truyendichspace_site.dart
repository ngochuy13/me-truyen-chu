import '../../api_types.dart';

/// Cấu hình & cách dựng URL của nguồn **truyendich.space** (TruyenDichAI) —
/// front-end Next.js ngồi trên một **JSON API** (`/api/...`, FastAPI).
///
/// Khả năng thật của site (đã probe 2026-09-30):
/// - Lướt/lọc = `/api/explore?page&size&sort&status&category` — gộp được cả
///   ba: `sort` ∈ `updated|created|view|recommended`, `status` ∈
///   `ongoing|completed`, `category` = slug thể loại. Trang vượt quá tổng trả
///   `items: []`.
/// - Thể loại: `/api/categories` (mảng `{id, name, slug}`).
/// - Tìm kiếm: `/api/novels/search?q&page&size`.
/// - Chi tiết: `/api/novels/{slug}` (404 `{"detail":"Novel not found"}`).
/// - Tác giả: `/api/authors/{slug}` — trả **mọi** truyện trong `novels`, không
///   phân trang.
/// - Danh sách chương: `/api/novels/{slug}/chapters?page&size` — `size` tối đa
///   **200**, trang vượt tổng trả `items: []`.
/// - Nội dung chương đọc từ **trang HTML** `/doc-truyen/{slug}/chuong-{n}`
///   chứ không từ `/api/.../chapters/{n}`: API hay trả `content: ""` kèm
///   `trust_challenge: verify_now` (đòi Turnstile) — trang SSR thì luôn có
///   chữ trong `#original-content-tab`.
class TruyenDichSpaceSite {
  /// Gốc site, **không** dấu `/` cuối.
  final String baseUrl;

  const TruyenDichSpaceSite({required this.baseUrl});

  /// Số truyện mỗi trang danh sách (đúng cỡ site tự dùng).
  static const int pageSize = 24;

  /// Số chương mỗi trang — trần của API (`size <= 200`).
  static const int chapterPageSize = 200;

  static const String explorePath = 'api/explore';
  static const String searchPath = 'api/novels/search';
  static const String categoriesPath = 'api/categories';

  String novelPath(String slug) => 'api/novels/$slug';
  String chaptersPath(String slug) => 'api/novels/$slug/chapters';
  String authorPath(String slug) => 'api/authors/$slug';

  /// Trang đọc chương — id là `{slug}/chuong-{n}`.
  String chapterPagePath(String id) => 'doc-truyen/$id';

  /// Query của `/api/explore` cho [filter] ở trang [page].
  Map<String, dynamic> exploreQuery(StoryFilter filter, int page) => {
    'page': page,
    'size': pageSize,
    'sort': _sortKey(filter.sort),
    'status': ?_statusKey(filter.status),
    if (filter.category.id.isNotEmpty) 'category': filter.category.id,
  };

  /// Kiểu sắp xếp app -> khoá `sort` của site. Kiểu site không có (đã tắt
  /// trong capabilities) rơi về `updated` cho an toàn.
  static String _sortKey(SortOption sort) => switch (sort) {
    SortOption.newest => 'created',
    SortOption.mostRead => 'view',
    _ => 'updated',
  };

  static String? _statusKey(StatusFilter status) => switch (status) {
    StatusFilter.updating => 'ongoing',
    StatusFilter.completed => 'completed',
    StatusFilter.all => null,
  };

  /// Bìa site trả đường dẫn tương đối (`/anh-bia/...webp`) -> nối host.
  String? coverUrl(String path) {
    if (path.isEmpty) return null;
    return path.startsWith('http') ? path : '$baseUrl$path';
  }
}

/// `truyendich.space` — truyện dịch + dịch AI + convert.
const TruyenDichSpaceSite kTruyenDichSpaceSite = TruyenDichSpaceSite(
  baseUrl: 'https://truyendich.space',
);
