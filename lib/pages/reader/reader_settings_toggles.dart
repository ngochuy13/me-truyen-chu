import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import 'reader_settings_controls.dart';

/// Nhóm công tắc hành vi của trình đọc + lối vào "Lọc nội dung".
class ReaderSettingsToggles extends StatelessWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  /// `null` = không hiện lối vào lọc nội dung.
  final VoidCallback? onOpenContentRules;

  const ReaderSettingsToggles({
    super.key,
    required this.settings,
    required this.onChanged,
    this.onOpenContentRules,
  });

  Widget _switch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onToggle,
  }) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(subtitle),
    value: value,
    onChanged: onToggle,
  );

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SettingsSectionLabel('Đọc'),
        _switch(
          title: 'Căn đều hai bên',
          subtitle: 'Mép phải thẳng hàng như sách in',
          value: s.justify,
          onToggle: (v) => onChanged(s.copyWith(justify: v)),
        ),
        _switch(
          title: 'Giữ màn hình sáng',
          subtitle: 'Màn hình không tự tắt khi đang đọc',
          value: s.keepScreenOn,
          onToggle: (v) => onChanged(s.copyWith(keepScreenOn: v)),
        ),
        _switch(
          title: 'Chạm mép để lật trang',
          subtitle: 'Chạm bên phải/trái để qua/lùi một màn, chạm giữa ẩn thanh',
          value: s.tapToPage,
          onToggle: (v) => onChanged(s.copyWith(tapToPage: v)),
        ),
        if (onOpenContentRules != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.filter_alt_outlined),
            title: const Text('Lọc nội dung'),
            subtitle: const Text(
              'Xoá hoặc thay chữ rác, quảng cáo trong chương',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenContentRules,
          ),
      ],
    );
  }
}
