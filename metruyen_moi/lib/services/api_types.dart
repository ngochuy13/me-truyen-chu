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
    'MeTruyenCV',
    'Truyện tiếng Việt · worker.metruyencv.com',
  );

  const Backend(this.label, this.description);
  final String label;
  final String description;
}

/// Phiên đăng nhập của **một** backend. `refreshToken` rỗng với backend không
/// dùng refresh (Laravel Sanctum).
class Session {
  final String token;
  final String refreshToken;
  final String userId;

  const Session({
    required this.token,
    required this.refreshToken,
    required this.userId,
  });
}

/// Trạng thái hoàn thành (mỗi backend tự map sang tham số của nó).
enum StatusFilter {
  all('Tất cả'),
  updating('Đang ra'),
  completed('Hoàn thành');

  const StatusFilter(this.label);
  final String label;
}

/// Đối tượng truyện (nam/nữ). Chỉ backend metruyencv hỗ trợ (`filter[gender]`).
enum SexFilter {
  all('Tất cả', null),
  male('Truyện nam', 1),
  female('Truyện nữ', 2);

  const SexFilter(this.label, this.value);
  final String label;
  final int? value;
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
  final SexFilter sex;

  const StoryFilter({
    this.status = StatusFilter.all,
    this.category = kAllCategories,
    this.sex = SexFilter.all,
  });

  StoryFilter copyWith({StatusFilter? status, Category? category, SexFilter? sex}) {
    return StoryFilter(
      status: status ?? this.status,
      category: category ?? this.category,
      sex: sex ?? this.sex,
    );
  }
}
