import 'package:flutter/material.dart';

import '../../models/reading.dart';
import '../../services/source/source_registry.dart';
import '../../theme/tokens.dart';
import '../../widgets/pill_choice.dart';
import '../home/active_filter_chip.dart';
import '../home/filter_menu.dart';
import 'reading_filter.dart';

/// Thanh lọc tab "Đang đọc": hàng pill tiến độ (kèm số truyện) + menu nguồn /
/// sắp xếp. Cùng bộ widget với thanh lọc trang chủ để hai nơi nhìn như một.
class ReadingFilterBar extends StatelessWidget {
  /// Toàn bộ danh sách **chưa lọc** — để đếm số truyện của từng pill và liệt
  /// kê nguồn, không thì chọn một pill xong các pill khác về 0 hết.
  final List<Reading> all;
  final ReadingFilter filter;
  final ValueChanged<ReadingFilter> onChanged;

  const ReadingFilterBar({
    super.key,
    required this.all,
    required this.filter,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sources = readingSourcesOf(all);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: AppSpace.normal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PillBar(padding: EdgeInsets.zero, children: _progressPills()),
          const SizedBox(height: 10),
          PillBar(
            padding: EdgeInsets.zero,
            children: [
              // Một nguồn thì menu nguồn chỉ có đúng một lựa chọn — giấu đi.
              if (sources.length > 1 || filter.source.isNotEmpty)
                _sourceMenu(sources),
              _sortMenu(),
              if (filter.isActive)
                ActiveFilterChip(
                  label: 'Xoá lọc',
                  onClear: () => onChanged(const ReadingFilter()),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _progressPills() {
    final inSource = filter.copyWith(progress: ReadingProgressFilter.all);
    return [
      for (final p in ReadingProgressFilter.values)
        PillChoice(
          label: '${p.label} · ${_count(inSource, p)}',
          selected: filter.progress == p,
          onTap: () => onChanged(filter.copyWith(progress: p)),
        ),
    ];
  }

  int _count(ReadingFilter inSource, ReadingProgressFilter p) =>
      all.where((r) => inSource.matches(r) && p.matches(r)).length;

  Widget _sourceMenu(List<String> sources) => FilterMenu<String>(
    icon: Icons.storage_outlined,
    current: filter.source,
    // Nguồn đang chọn có thể vừa hết truyện (xoá/ẩn) — vẫn giữ trong menu để
    // pill không mất nhãn.
    values: [
      '',
      ...sources,
      if (!sources.contains(filter.source) && filter.source.isNotEmpty)
        filter.source,
    ],
    labelOf: (id) => id.isEmpty ? 'Mọi nguồn' : SourceRegistry.byId(id).label,
    isDefault: (id) => id.isEmpty,
    onSelected: (id) => onChanged(filter.copyWith(source: id)),
  );

  Widget _sortMenu() => FilterMenu<ReadingSort>(
    icon: Icons.swap_vert_rounded,
    current: filter.sort,
    values: ReadingSort.values,
    labelOf: (s) => s.label,
    isDefault: (s) => s == ReadingSort.recent,
    onSelected: (s) => onChanged(filter.copyWith(sort: s)),
  );
}
