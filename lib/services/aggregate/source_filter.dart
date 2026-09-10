import '../../models/category.dart';
import '../../utils/vietnamese.dart';
import '../metruyen_api.dart';

/// Dịch bộ lọc của trang chủ sang đúng "tiếng" của **một** nguồn.
///
/// Mỗi nguồn có bộ thể loại riêng với id riêng, và làm được những kiểu lọc
/// khác nhau. Đưa thẳng bộ lọc của nguồn này sang nguồn kia là ra kết quả sai
/// mà không báo lỗi: id thể loại của metruyencv rơi vào truyenfull chỉ cho ra
/// một danh sách vô nghĩa.
///
/// Nguyên tắc: **nguồn nào không lọc đúng được thì bỏ khỏi lượt gom**, chứ
/// không lặng lẽ trả danh sách chưa lọc. Người dùng chọn "Truyện nữ" mà trang
/// chủ trộn vào truyện nam từ 30 nguồn không hiểu bộ lọc thì bộ lọc coi như
/// hỏng — thà hiện ít nguồn hơn và nói rõ đang gom từ mấy nguồn.
class SourceFilterResolver {
  const SourceFilterResolver();

  /// Bộ lọc đã dịch cho [api], hoặc `null` khi nguồn không phục vụ được.
  Future<StoryFilter?> resolve(MeTruyenApi api, StoryFilter filter) async {
    final can = api.can;
    if (!can.sorts.contains(filter.sort)) return null;
    if (filter.status != StatusFilter.all && !can.statusFilter) return null;
    if (filter.sex != SexFilter.all && !can.genderFilter) return null;
    if (filter.category.id.isEmpty) return filter;
    if (!can.categoryFilter) return null;

    final category = await _categoryLike(api, filter.category);
    if (category == null) return null;
    return filter.copyWith(category: category);
  }

  /// Thể loại của [api] tương ứng với [wanted] — khớp theo **tên đã chuẩn hoá**
  /// vì id là của riêng từng nguồn. `null` khi nguồn không có thể loại đó.
  ///
  /// Danh sách thể loại đã được `MeTruyenApi` đệm theo nguồn (TTL 1 giờ) nên
  /// lọc theo thể loại chỉ tốn một lượt gọi mạng cho mỗi nguồn, không phải mỗi
  /// trang.
  Future<Category?> _categoryLike(MeTruyenApi api, Category wanted) async {
    final target = foldForMatch(wanted.name);
    if (target.isEmpty) return null;
    final List<Category> all;
    try {
      all = await api.fetchCategories();
    } on ApiException {
      return null; // không lấy được danh mục -> không dám đoán, bỏ nguồn
    }
    for (final c in all) {
      if (foldForMatch(c.name) == target) return c;
    }
    return null;
  }
}
