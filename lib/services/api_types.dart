import '../models/category.dart';
import 'jwt.dart';

/// Lỗi có thông điệp thân thiện để hiển thị cho người dùng.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Phiên đăng nhập của **một** nguồn. `refreshToken` rỗng với backend không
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

  /// Khoảng thời gian trước hạn mà đã coi là "sắp chết" và nên làm mới.
  ///
  /// Rộng tay: mở app rồi đọc một mạch nửa tiếng, làm mới đúng phút chót nghĩa
  /// là token chết giữa chừng lúc đang lật chương.
  static const _kRenewWindow = Duration(minutes: 10);

  /// Thời điểm token hết hạn, đọc từ claim `exp` khi token là JWT (idToken
  /// Firebase, JWT của luồng OAuth). `null` với token đục — không suy ra được,
  /// phải chờ máy chủ từ chối mới biết.
  ///
  /// Là getter chứ không phải trường lưu trên đĩa: giá trị nằm sẵn trong chính
  /// token, lưu thêm một bản chỉ tạo ra cơ hội cho hai bản lệch nhau.
  DateTime? get expiresAt => jwtExpiry(token);

  /// Token đã chắc chắn chết. `false` khi không đọc được hạn (token đục).
  bool get isExpired {
    final at = expiresAt;
    return at != null && !DateTime.now().isBefore(at);
  }

  /// Đã tới lúc nên làm mới. `false` khi không đọc được hạn.
  bool get needsRenew {
    final at = expiresAt;
    return at != null && DateTime.now().isAfter(at.subtract(_kRenewWindow));
  }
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

/// Cách sắp xếp danh sách truyện.
///
/// Nguồn khai những kiểu nó làm được trong `SourceCapabilities.sorts` rồi tự
/// map sang tham số của backend mình — UI chỉ hiện đúng phần nguồn làm được.
enum SortOption {
  latest('Mới cập nhật'),
  newest('Truyện mới'),
  mostRead('Đọc nhiều'),
  weeklyRead('Đọc nhiều tuần'),
  topRated('Đánh giá cao'),
  mostCommented('Bình luận');

  const SortOption(this.label);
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

/// Bộ lọc cho màn hình Home (sắp xếp + trạng thái + thể loại). Danh sách thể
/// loại lấy động từ backend đang chọn.
class StoryFilter {
  final StatusFilter status;
  final Category category;
  final SexFilter sex;
  final SortOption sort;

  const StoryFilter({
    this.status = StatusFilter.all,
    this.category = kAllCategories,
    this.sex = SexFilter.all,
    this.sort = SortOption.latest,
  });

  StoryFilter copyWith({
    StatusFilter? status,
    Category? category,
    SexFilter? sex,
    SortOption? sort,
  }) {
    return StoryFilter(
      status: status ?? this.status,
      category: category ?? this.category,
      sex: sex ?? this.sex,
      sort: sort ?? this.sort,
    );
  }
}
