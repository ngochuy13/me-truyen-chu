import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';

/// Nhãn của một mục trong bảng cài đặt.
class SettingsSectionLabel extends StatelessWidget {
  final String text;
  const SettingsSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleSmall);
}

/// Thanh chỉnh cỡ chữ, hai đầu là chữ A nhỏ và A to.
class FontSizeControl extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;

  const FontSizeControl({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _SliderRow(
      leading: const Text('A', style: TextStyle(fontSize: 15)),
      trailing: const Text('A', style: TextStyle(fontSize: 26)),
      value: value,
      min: kReaderFontMin,
      max: kReaderFontMax,
      divisions: (kReaderFontMax - kReaderFontMin).round(),
      label: value.round().toString(),
      onChanged: onChanged,
    );
  }
}

/// Thanh chỉnh giãn dòng.
class LineHeightControl extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;

  const LineHeightControl({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _SliderRow(
      leading: const Icon(Icons.density_small_rounded, size: 20),
      trailing: const Icon(Icons.density_medium_rounded, size: 22),
      value: value,
      min: kReaderLineHeightMin,
      max: kReaderLineHeightMax,
      // Bước 0.05 cho chỉnh được mượt mà vẫn bám nấc.
      divisions: ((kReaderLineHeightMax - kReaderLineHeightMin) / 0.05).round(),
      label: value.toStringAsFixed(2),
      onChanged: onChanged,
    );
  }
}

class _SliderRow extends StatelessWidget {
  final Widget leading;
  final Widget trailing;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.leading,
    required this.trailing,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 34, child: Center(child: leading)),
        Expanded(
          // Vẫn bám nấc, nhưng giấu các chấm nấc cho thanh trượt sạch mắt.
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 0),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              label: label,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(width: 34, child: Center(child: trailing)),
      ],
    );
  }
}

/// Dải màu nền, cuộn ngang được khi máy hẹp.
class ThemePalette extends StatelessWidget {
  final String selectedId;
  final ValueChanged<String> onSelected;

  const ThemePalette({
    super.key,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kReaderThemes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final theme = kReaderThemes[i];
          return _ThemeDot(
            theme: theme,
            selected: theme.id == selectedId,
            onTap: () => onSelected(theme.id),
          );
        },
      ),
    );
  }
}

class _ThemeDot extends StatelessWidget {
  final ReaderTheme theme;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeDot({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: theme.name,
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: theme.bg,
            shape: BoxShape.circle,
            border: Border.all(
              // Nền sáng gần trùng màu sheet -> viền phải đủ đậm để thấy ô.
              color: selected ? accent : Theme.of(context).colorScheme.outline,
              width: selected ? 2.5 : 1.2,
            ),
          ),
          child: selected
              ? Icon(Icons.check_rounded, size: 20, color: theme.text)
              : null,
        ),
      ),
    );
  }
}

/// Danh sách font, mỗi dòng hiển thị bằng chính font đó.
class FontList extends StatelessWidget {
  final String selectedId;
  final ValueChanged<String> onSelected;

  const FontList({
    super.key,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color;
    return Column(
      children: [
        for (final font in kReaderFonts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            title: Text(
              font.name,
              style: font.apply(TextStyle(fontSize: 17, color: textColor)),
            ),
            trailing: font.id == selectedId
                ? Icon(Icons.check_rounded, color: accent)
                : null,
            onTap: () => onSelected(font.id),
          ),
      ],
    );
  }
}
