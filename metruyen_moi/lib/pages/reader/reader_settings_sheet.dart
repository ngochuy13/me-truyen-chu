import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import 'reader_settings_controls.dart';

/// Bảng cài đặt hiển thị của trình đọc: cỡ chữ, giãn dòng, nền và font.
///
/// Sheet tự giữ trạng thái để chỉnh tới đâu thấy ngay tới đó, đồng thời bắn
/// giá trị mới ra ngoài cho trình đọc áp dụng và lưu lại.
Future<void> showReaderSettings(
  BuildContext context, {
  required ReaderSettings settings,
  required ValueChanged<ReaderSettings> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ReaderSettingsSheet(settings: settings, onChanged: onChanged),
  );
}

class _ReaderSettingsSheet extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  const _ReaderSettingsSheet({required this.settings, required this.onChanged});

  @override
  State<_ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<_ReaderSettingsSheet> {
  late ReaderSettings _settings = widget.settings;

  void _apply(ReaderSettings next) {
    if (next == _settings) return;
    widget.onChanged(next);
    setState(() => _settings = next);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      // Không cho sheet nuốt gần hết màn hình; dài hơn thì cuộn.
      constraints: BoxConstraints(maxHeight: media.size.height * 0.72),
      child: SingleChildScrollView(
        // Chừa chỗ cho thanh home indicator, không thì dòng cuối bị che.
        padding: EdgeInsets.fromLTRB(20, 0, 20, 28 + media.viewPadding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SettingsSectionLabel('Cỡ chữ'),
            FontSizeControl(
              value: _settings.fontSize,
              onChanged: (v) => _apply(_settings.copyWith(fontSize: v)),
            ),
            const SizedBox(height: 18),
            const SettingsSectionLabel('Giãn dòng'),
            LineHeightControl(
              value: _settings.lineHeight,
              onChanged: (v) => _apply(_settings.copyWith(lineHeight: v)),
            ),
            const SizedBox(height: 18),
            const SettingsSectionLabel('Màu nền'),
            const SizedBox(height: 12),
            ThemePalette(
              selectedId: _settings.themeId,
              onSelected: (id) => _apply(_settings.copyWith(themeId: id)),
            ),
            const SizedBox(height: 22),
            const SettingsSectionLabel('Font chữ'),
            const SizedBox(height: 6),
            FontList(
              selectedId: _settings.fontId,
              onSelected: (id) => _apply(_settings.copyWith(fontId: id)),
            ),
          ],
        ),
      ),
    );
  }
}
