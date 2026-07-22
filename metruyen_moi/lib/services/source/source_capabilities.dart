/// Những gì một nguồn truyện **làm được**, khai báo một lần thay vì rải cờ
/// `supportsX` khắp nơi.
///
/// UI đọc cờ ở đây để ẩn/hiện điều khiển, nên nguồn mới chỉ cần khai đúng khả
/// năng của mình là màn hình tự thích ứng — không phải sửa widget.
///
/// Mặc định là "làm được", vì đa số nguồn có đủ; nguồn thiếu gì thì tắt cờ đó.
class SourceCapabilities {
  /// Đăng ký tài khoản ngay trong app (màn Tài khoản).
  final bool register;

  /// Tìm truyện theo từ khoá.
  final bool search;

  /// Có bảng xếp hạng (màn Xếp hạng).
  final bool ranking;

  /// Lọc theo trạng thái đang ra / hoàn thành (màn Danh sách).
  final bool statusFilter;

  /// Lọc theo thể loại (màn Danh sách).
  final bool categoryFilter;

  /// Lọc theo giới — truyện nam / truyện nữ (màn Danh sách).
  final bool genderFilter;

  /// Đồng bộ tiến độ đọc lên máy chủ (màn Đang đọc).
  final bool readingSync;

  const SourceCapabilities({
    this.register = true,
    this.search = true,
    this.ranking = true,
    this.statusFilter = true,
    this.categoryFilter = true,
    this.genderFilter = false,
    this.readingSync = true,
  });

  /// Màn Danh sách có điều khiển lọc nào để hiện không.
  bool get hasAnyFilter => statusFilter || categoryFilter || genderFilter;
}
