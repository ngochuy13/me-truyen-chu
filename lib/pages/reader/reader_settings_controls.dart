import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import '../../theme/tokens.dart';

/// Nhãn của một mục trong bảng cài đặt.
class SettingsSectionLabel extends StatelessWidget {
  final String text;
  const SettingsSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleSmall);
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
          duration: AppMotion.swap,
          curve: AppMotion.curve,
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
