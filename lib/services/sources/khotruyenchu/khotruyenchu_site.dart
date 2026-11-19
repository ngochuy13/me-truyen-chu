/// Cấu hình nguồn **Kho Truyện Chữ / Tàng Kinh Các** (`khotruyenchu.fun`) —
/// nhóm dịch truyện Qidian, WordPress theme Blocksy (không phải Madara).
///
/// Khác các nguồn cào khác: site để ngỏ **REST API chuẩn của WordPress**. Truyện
/// là taxonomy `bo_truyen` (có tên, mô tả, số chương), mỗi chương là một post
/// gắn term đó — nên chương và nội dung đọc qua JSON, khỏi cào HTML. Chỉ ảnh
/// bìa + tác giả + thể loại là không có trong API, phải lấy từ trang HTML.
///
/// Nội dung lấy qua API còn né được dòng watermark "Web copy vui lòng để lại
/// nguồn…" mà site chỉ chèn khi render trang HTML.
class KhoTruyenChuSite {
  /// Gốc site, không dấu `/` cuối.
  final String baseUrl;

  const KhoTruyenChuSite({required this.baseUrl});

  /// Danh sách truyện (term `bo_truyen`).
  static const String termsPath = 'wp-json/wp/v2/bo_truyen';

  /// Chương (post).
  static const String postsPath = 'wp-json/wp/v2/posts';

  /// WordPress cho tối đa 100 mục mỗi trang.
  static const int pageSize = 100;

  static const String _termFields = 'id,slug,name,count,description';

  /// Trang HTML chi tiết truyện — id truyện là slug term.
  String bookPath(String slug) => 'truyen/$slug/';

  /// Mọi truyện của kho (cả kho chỉ vài chục bộ — một trang là đủ).
  Map<String, dynamic> allTermsQuery() => {
    'per_page': pageSize,
    'orderby': 'count',
    'order': 'desc',
    '_fields': _termFields,
  };

  Map<String, dynamic> searchTermsQuery(String keyword) => {
    'search': keyword,
    'per_page': 20,
    '_fields': _termFields,
  };

  Map<String, dynamic> termBySlugQuery(String slug) => {
    'slug': slug,
    '_fields': _termFields,
  };

  /// Một trang chương của truyện [termId], **cũ → mới** (chương đăng tuần tự).
  Map<String, dynamic> chaptersQuery(int termId, int page) => {
    'bo_truyen': termId,
    'per_page': pageSize,
    'page': page,
    'orderby': 'date',
    'order': 'asc',
    '_fields': 'slug,title',
  };

  Map<String, dynamic> chapterBySlugQuery(String slug) => {
    'slug': slug,
    '_fields': 'slug,title,content',
  };
}

/// `khotruyenchu.fun` (`khotruyenchu.space` cũ 301 sang đây).
const KhoTruyenChuSite kKhoTruyenChuSite = KhoTruyenChuSite(
  baseUrl: 'https://khotruyenchu.fun',
);
