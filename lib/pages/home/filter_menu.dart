import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../widgets/pill_choice.dart';

class FilterMenu<T> extends StatelessWidget {
  final IconData icon;
  final T current;
  final List<T> values;
  final String Function(T) labelOf;
  final bool Function(T)? isDefault;
  final ValueChanged<T> onSelected;

  const FilterMenu({
    super.key,
    required this.icon,
    required this.current,
    required this.values,
    required this.labelOf,
    required this.onSelected,
    this.isDefault,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final active = isDefault == null ? true : !isDefault!(current);
    return PopupMenuButton<T>(
      initialValue: current,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(maxHeight: 420, minWidth: 220),
      itemBuilder: (context) => [
        for (final v in values)
          PopupMenuItem<T>(
            value: v,
            child: Row(
              children: [
                Icon(
                  v == current
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: v == current
                      ? palette.accentOnSurface
                      : palette.textFaint,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(labelOf(v))),
              ],
            ),
          ),
      ],
      // Cùng PillChoice với chip trạng thái -> cả thanh lọc chung một chiều cao.
      child: PillChoice(
        label: labelOf(current),
        selected: active,
        icon: icon,
        showChevron: true,
      ),
    );
  }
}
