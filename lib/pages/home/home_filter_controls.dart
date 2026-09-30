import 'package:flutter/material.dart';

import '../../models/category.dart';
import '../../services/aggregate/multi_source_feed.dart';
import '../../services/api_types.dart';
import '../../services/source/novel_source.dart';
import '../../services/source/source_capabilities.dart';
import '../../services/source/source_registry.dart';
import '../../theme/tokens.dart';
import '../../widgets/pill_choice.dart';
import '../../widgets/story_section.dart';
import 'active_filter_chip.dart';
import 'filter_menu.dart';

/// Khối điều khiển lọc của trang chủ — chỉ hiện những thứ nhóm nguồn đang gom
/// làm được.
class HomeFilterControls extends StatelessWidget {
  final SourceCapabilities can;

  /// Lượt gom đang lấy truyện từ mấy nguồn, mấy nguồn hỏng.
  final FeedScope scope;

  /// Mọi nguồn đang bật — các lựa chọn của menu "Nguồn".
  final List<NovelSource> sources;

  /// Nguồn đang lọc riêng; `null` = gom mọi nguồn.
  final NovelSource? onlySource;
  final List<Category> categories;
  final StoryFilter filter;
  final bool filterActive;
  final List<ActiveFilterChip> activeFilterChips;
  final ValueChanged<StoryFilter> onApplyFilter;

  /// Chọn nguồn theo id; id rỗng = tất cả nguồn.
  final ValueChanged<String> onApplySource;
  final VoidCallback onResetFilters;

  const HomeFilterControls({
    super.key,
    required this.can,
    required this.scope,
    required this.sources,
    required this.onlySource,
    required this.categories,
    required this.filter,
    required this.filterActive,
    required this.activeFilterChips,
    required this.onApplyFilter,
    required this.onApplySource,
    required this.onResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    final menus = <Widget>[
      // Menu PopupMenuButton không chọn được giá trị `null` -> đi bằng id,
      // chuỗi rỗng là "Tất cả nguồn".
      if (sources.length > 1)
        FilterMenu<String>(
          icon: Icons.public_rounded,
          current: onlySource?.id ?? '',
          values: ['', for (final s in sources) s.id],
          labelOf: (id) => SourceRegistry.find(id)?.label ?? 'Tất cả nguồn',
          isDefault: (id) => id.isEmpty,
          onSelected: onApplySource,
        ),
      if (can.sorts.length > 1)
        FilterMenu<SortOption>(
          icon: Icons.swap_vert_rounded,
          current: filter.sort,
          values: can.sorts,
          labelOf: (v) => v.label,
          isDefault: (v) => v == SortOption.latest,
          onSelected: (v) => onApplyFilter(filter.copyWith(sort: v)),
        ),
      if (can.categoryFilter)
        FilterMenu<Category>(
          icon: Icons.category_outlined,
          current: filter.category,
          values: [kAllCategories, ...categories],
          labelOf: (v) => v.name,
          isDefault: (v) => v.id.isEmpty,
          onSelected: (v) => onApplyFilter(filter.copyWith(category: v)),
        ),
      if (can.genderFilter)
        FilterMenu<SexFilter>(
          icon: Icons.wc_outlined,
          current: filter.sex,
          values: SexFilter.values,
          labelOf: (v) => v.label,
          isDefault: (v) => v == SexFilter.all,
          onSelected: (v) => onApplyFilter(filter.copyWith(sex: v)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tiêu đề chạy theo kiểu sắp xếp -> nhìn là biết danh sách đang là gì.
        SectionHeader(title: filter.sort.label),
        _ScopeLine(text: _scopeText()),
        if (can.statusFilter) ...[
          PillBar(
            children: [
              for (final s in StatusFilter.values)
                PillChoice(
                  label: s.label,
                  selected: filter.status == s,
                  onTap: () => onApplyFilter(filter.copyWith(status: s)),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (menus.isNotEmpty) PillBar(children: menus),
        if (filterActive) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ...activeFilterChips,
              ActiveFilterChip(label: 'Xoá tất cả', onClear: onResetFilters),
            ],
          ),
        ],
        SizedBox(height: can.hasAnyFilter ? 12 : 4),
      ],
    );
  }

  String _scopeText() {
    final only = onlySource;
    if (only != null) {
      return scope.degraded
          ? 'Chỉ nguồn ${only.label} · nguồn đang lỗi'
          : 'Chỉ nguồn ${only.label}';
    }
    return scope.degraded
        ? 'Gom từ ${scope.live}/${scope.total} nguồn · ${scope.failed} nguồn đang lỗi'
        : 'Gom từ ${scope.total} nguồn';
  }
}

/// Dòng "gom từ N nguồn".
///
/// Trang chủ trộn truyện của hàng chục site; không nói ra thì người dùng
/// tưởng app chỉ đọc mỗi nguồn đang đăng nhập, và mỗi lần vài site chết lại
/// tưởng app hỏng. Đây cũng là chỗ giải thích khi bộ lọc làm rụng bớt nguồn
/// (nguồn không hiểu bộ lọc bị loại khỏi lượt gom).
class _ScopeLine extends StatelessWidget {
  final String text;
  const _ScopeLine({required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(Icons.layers_outlined, size: 13, color: palette.textFaint),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: palette.textFaint),
            ),
          ),
        ],
      ),
    );
  }
}
