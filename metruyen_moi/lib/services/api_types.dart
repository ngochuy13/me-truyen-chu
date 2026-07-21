import '../models/category.dart';

/// Lỗi có thông điệp thân thiện để hiển thị cho người dùng.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Backend nguồn truyện. App chạy được cả hai, đổi trong tab Tài khoản.
enum Backend {
  metruyenchu(
    'Mê Truyện Chữ',
    'Truyện tiếng Việt · api-app.metruyenchu.co',
  ),
  lono(
    'Novel Fever',
    'Novel tiếng Anh · api.lonoapp.net',
  );

  const Backend(this.label, this.description);
  final String label;
  final String description;
}

/// Trạng thái hoàn thành (mỗi backend tự map sang tham số của nó).
enum StatusFilter {
  all('Tất cả'),
  updating('Đang ra'),
  completed('Hoàn thành');

  const StatusFilter(this.label);
  final String label;
}

/// Tiêu chí bảng xếp hạng (mỗi backend tự map).
enum LeaderboardType {
  overall('Nổi bật', 'view'),
  week('Trong tuần', 'week'),
  vote('Đề cử', 'vote'),
  comment('Bình luận', 'comment');

  const LeaderboardType(this.label, this.value);
  final String label;
  final String value;
}

/// Bộ lọc cho màn hình Home (trạng thái + thể loại). Danh sách thể loại lấy
/// động từ backend đang chọn.
class StoryFilter {
  final StatusFilter status;
  final Category category;

  const StoryFilter({
    this.status = StatusFilter.all,
    this.category = kAllCategories,
  });

  StoryFilter copyWith({StatusFilter? status, Category? category}) {
    return StoryFilter(
      status: status ?? this.status,
      category: category ?? this.category,
    );
  }
}
