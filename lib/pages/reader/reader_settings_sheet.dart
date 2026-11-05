import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import 'reader_settings_controls.dart';
import 'reader_settings_toggles.dart';
import 'reader_slider.dart';

/// Bảng cài đặt hiển thị của trình đọc: chữ, bố cục, nền, độ sáng, hành vi.
///
/// Kéo slider thì [onChanged] bắn liên tục để thấy ngay kết quả (giá trị sống),
/// còn [onCommitted] chỉ chạy một lần khi nhả tay — lúc đó reader mới "commit"
/// thay đổi bố cục (lưu đĩa + khôi phục vị trí đọc), tránh ghi đĩa/relayout nặng
/// cho từng nấc trượt. Chọn rời rạc (nền, font, công tắc) thì commit luôn.
Future<void> showReaderSettings(
  BuildContext context, {
  required ReaderSettings settings,
  required ValueChanged<ReaderSettings> onChanged,
  VoidCallback? onCommitted,
  VoidCallback? onOpenContentRules,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ReaderSettingsSheet(
      settings: settings,
      onChanged: onChanged,
      onCommitted: onCommitted,
      onOpenContentRules: onOpenContentRules,
    ),
  );
}

class _ReaderSettingsSheet extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final VoidCallback? onCommitted;
  final VoidCallback? onOpenContentRules;

  const _ReaderSettingsSheet({
    required this.settings,
    required this.onChanged,
    this.onCommitted,
    this.onOpenContentRules,
  });

  @override
  State<_ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<_ReaderSettingsSheet> {
  late ReaderSettings _settings = widget.settings;

  /// Chọn rời rạc (một lần bấm): áp + commit ngay. Trước đây đổi nền/font chỉ
  /// được lưu khi tiện tay kéo một slider — chọn xong thoát ra là mất.
  void _apply(ReaderSettings next) {
    if (next == _settings) return;
    widget.onChanged(next);
    setState(() => _settings = next);
    _commit();
  }

  /// Kéo slider: chỉ preview. Không setState sheet — [ReaderSlider] tự giữ
  /// giá trị đang kéo, nên mỗi nấc chỉ build lại chính nó.
  void _preview(ReaderSettings next) {
    _settings = next;
    widget.onChanged(next);
  }

  void _commit() => widget.onCommitted?.call();

  /// Nhả tay khỏi slider: dựng lại sheet một lần cho mọi control khác thấy giá
  /// trị mới (chọn nền ngay sau đó không được mang cỡ chữ cũ về), rồi commit.
  void _sliderEnd() {
    setState(() {});
    _commit();
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required double step,
    required String Function(double) format,
    required Widget leading,
    required Widget trailing,
    required ReaderSettings Function(double) update,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SettingsSectionLabel(label),
      ReaderSlider(
        value: value,
        min: min,
        max: max,
        divisions: ((max - min) / step).round(),
        label: format,
        leading: leading,
        trailing: trailing,
        onChanged: (v) => _preview(update(v)),
        onChangeEnd: _sliderEnd,
      ),
      const SizedBox(height: 14),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final s = _settings;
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
            _slider(
              label: 'Cỡ chữ',
              value: s.fontSize,
              min: kReaderFontMin,
              max: kReaderFontMax,
              step: 1,
              format: (v) => v.round().toString(),
              leading: const Text('A', style: TextStyle(fontSize: 15)),
              trailing: const Text('A', style: TextStyle(fontSize: 26)),
              update: (v) => _settings.copyWith(fontSize: v),
            ),
            _slider(
              label: 'Giãn dòng',
              value: s.lineHeight,
              min: kReaderLineHeightMin,
              max: kReaderLineHeightMax,
              // Bước 0.05 cho chỉnh được mượt mà vẫn bám nấc.
              step: 0.05,
              format: (v) => v.toStringAsFixed(2),
              leading: const Icon(Icons.density_small_rounded, size: 20),
              trailing: const Icon(Icons.density_medium_rounded, size: 22),
              update: (v) => _settings.copyWith(lineHeight: v),
            ),
            _slider(
              label: 'Khoảng cách đoạn',
              value: s.paragraphGap,
              min: kReaderParagraphGapMin,
              max: kReaderParagraphGapMax,
              step: 2,
              format: (v) => v.round().toString(),
              leading: const Icon(Icons.format_line_spacing_rounded, size: 18),
              trailing: const Icon(Icons.format_line_spacing_rounded, size: 24),
              update: (v) => _settings.copyWith(paragraphGap: v),
            ),
            _slider(
              label: 'Lề hai bên',
              value: s.horizontalPadding,
              min: kReaderPaddingMin,
              max: kReaderPaddingMax,
              step: 2,
              format: (v) => v.round().toString(),
              leading: const Icon(Icons.format_indent_decrease, size: 20),
              trailing: const Icon(Icons.format_indent_increase, size: 20),
              update: (v) => _settings.copyWith(horizontalPadding: v),
            ),
            _slider(
              label: 'Độ sáng',
              value: s.brightness,
              min: kReaderBrightnessMin,
              max: kReaderBrightnessMax,
              step: 0.05,
              format: (v) => '${(v * 100).round()}%',
              leading: const Icon(Icons.brightness_low_rounded, size: 20),
              trailing: const Icon(Icons.brightness_high_rounded, size: 22),
              update: (v) => _settings.copyWith(brightness: v),
            ),
            const SettingsSectionLabel('Màu nền'),
            const SizedBox(height: 12),
            ThemePalette(
              selectedId: s.themeId,
              onSelected: (id) => _apply(s.copyWith(themeId: id)),
            ),
            const SizedBox(height: 22),
            const SettingsSectionLabel('Font chữ'),
            const SizedBox(height: 6),
            FontList(
              selectedId: s.fontId,
              onSelected: (id) => _apply(s.copyWith(fontId: id)),
            ),
            const SizedBox(height: 16),
            ReaderSettingsToggles(
              settings: s,
              onChanged: _apply,
              onOpenContentRules: widget.onOpenContentRules,
            ),
          ],
        ),
      ),
    );
  }
}
