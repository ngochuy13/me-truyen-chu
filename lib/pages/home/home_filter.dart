import 'package:flutter/widgets.dart';

import '../../models/category.dart';
import '../../services/api_types.dart';
import '../../services/source/source_capabilities.dart';
import 'active_filter_chip.dart';

/// Những phép tính thuần quanh bộ lọc trang chủ, tách khỏi `HomePage` để màn
/// đó chỉ còn lo chuyện nạp dữ liệu.
extension HomeFilterX on StoryFilter {
  /// Có chiều lọc nào khác mặc định không — quyết định hiện dải chip "đang lọc
  /// theo X" và nút xoá lọc ở màn rỗng.
  bool get isActive =>
      status != StatusFilter.all ||
      category.id.isNotEmpty ||
      sex != SexFilter.all ||
      sort != SortOption.latest;

  /// So sánh theo giá trị — [StoryFilter] không có `==` riêng, mà đổi bộ lọc
  /// thành một bộ y hệt thì không được phép nạp lại cả danh sách.
  bool sameAs(StoryFilter other) =>
      other.status == status &&
      other.category.id == category.id &&
      other.sex == sex &&
      other.sort == sort;

  /// Bộ lọc lưu từ lần trước có thể chứa kiểu sắp xếp mà **không nguồn nào**
  /// đang bật làm được -> lùi về mặc định thay vì hiện một mục ma trong menu.
  StoryFilter supportedBy(SourceCapabilities can) =>
      can.sorts.contains(sort) ? this : copyWith(sort: SortOption.latest);
}

/// Mỗi chiều lọc đang bật thành một chip xoá được — lọc nhanh liên tục thì
/// nhìn là biết danh sách đang bị giới hạn bởi gì, và xoá được từng cái.
List<ActiveFilterChip> activeFilterChips(
  StoryFilter filter,
  ValueChanged<StoryFilter> apply,
) => [
  if (filter.category.id.isNotEmpty)
    ActiveFilterChip(
      label: filter.category.name,
      onClear: () => apply(filter.copyWith(category: kAllCategories)),
    ),
  if (filter.status != StatusFilter.all)
    ActiveFilterChip(
      label: filter.status.label,
      onClear: () => apply(filter.copyWith(status: StatusFilter.all)),
    ),
  if (filter.sex != SexFilter.all)
    ActiveFilterChip(
      label: filter.sex.label,
      onClear: () => apply(filter.copyWith(sex: SexFilter.all)),
    ),
  if (filter.sort != SortOption.latest)
    ActiveFilterChip(
      label: filter.sort.label,
      onClear: () => apply(filter.copyWith(sort: SortOption.latest)),
    ),
];
