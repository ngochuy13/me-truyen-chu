import '../api_types.dart';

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

  /// Các kiểu sắp xếp nguồn làm được (màn Danh sách), theo thứ tự hiển thị.
  /// Một mục -> UI ẩn hẳn menu sắp xếp.
  final List<SortOption> sorts;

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
    this.sorts = SortOption.values,
  });

  /// Khả năng **gộp** của một nhóm nguồn: làm được ở *ít nhất một* nguồn thì
  /// coi như cả nhóm làm được.
  ///
  /// Dùng cho các màn gom đa nguồn (Trang chủ, Tìm kiếm): điều khiển lọc phải
  /// hiện khi có nguồn nào đó hiểu nó, còn nguồn không hiểu thì `SourceFilterResolver`
  /// tự loại khỏi lượt gom. Lấy giao thay vì hợp thì gần như mọi bộ lọc biến
  /// mất, vì chỉ cần một nguồn cào HTML nghèo nàn là đủ kéo cả nhóm xuống.
  factory SourceCapabilities.union(Iterable<SourceCapabilities> all) {
    final list = all.toList();
    if (list.isEmpty) return const SourceCapabilities();
    bool any(bool Function(SourceCapabilities c) pick) => list.any(pick);
    final sorts = {for (final c in list) ...c.sorts};
    return SourceCapabilities(
      register: any((c) => c.register),
      search: any((c) => c.search),
      ranking: any((c) => c.ranking),
      statusFilter: any((c) => c.statusFilter),
      categoryFilter: any((c) => c.categoryFilter),
      genderFilter: any((c) => c.genderFilter),
      readingSync: any((c) => c.readingSync),
      // Giữ thứ tự khai trong enum, không phải thứ tự gặp: menu sắp xếp phải
      // đứng yên khi người dùng bật/tắt nguồn.
      sorts: [
        for (final s in SortOption.values)
          if (sorts.contains(s)) s,
      ],
    );
  }

  /// Màn Danh sách có điều khiển lọc nào để hiện không.
  bool get hasAnyFilter =>
      statusFilter || categoryFilter || genderFilter || sorts.length > 1;
}
