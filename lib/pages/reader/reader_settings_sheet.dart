import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import 'reader_settings_controls.dart';

/// Bảng cài đặt hiển thị của trình đọc: cỡ chữ, giãn dòng, nền và font.
///
/// Kéo slider thì [onChanged] bắn liên tục để thấy ngay kết quả (giá trị sống),
/// còn [onCommitted] chỉ chạy một lần khi nhả tay — lúc đó reader mới "commit"
/// thay đổi bố cục (lưu đĩa + khôi phục vị trí đọc), tránh ghi đĩa/relayout nặng
/// cho từng nấc trượt.
Future<void> showReaderSettings(
  BuildContext context, {
  required ReaderSettings settings,
  required ValueChanged<ReaderSettings> onChanged,
  VoidCallback? onCommitted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ReaderSettingsSheet(
      settings: settings,
      onChanged: onChanged,
      onCommitted: onCommitted,
    ),
  );
}

class _ReaderSettingsSheet extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final VoidCallback? onCommitted;

  const _ReaderSettingsSheet({
    required this.settings,
    required this.onChanged,
    this.onCommitted,
  });

  @override
  State<_ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<_ReaderSettingsSheet> {
  late ReaderSettings _settings = widget.settings;

  void _apply(ReaderSettings next) {
    if (next == _settings) return;
    widget.onChanged(next);
    // Theme/font chọn rời rạc (một lần bấm) -> setState sheet là đáng; còn kéo
    // slider cỡ chữ/giãn dòng thì do _LocalSlider giữ state riêng, nên việc này
    // CHỈ build lại sheet khi đổi nền/font, không phải mỗi nấc trượt.
    setState(() => _settings = next);
  }

  /// Giá trị layout cuối cùng mà người dùng nhả tay ở đó — commit một lần.
  void _applyCommitted() {
    if (widget.onCommitted != null) widget.onCommitted!();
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
            // Sử dụng bản slider tự quản nội bộ: kéo nóc chỉ build lại chính
            // nó (nhãn số + thumb), không kéo theo cả sheet/palette/font list.
            _LocalSlider(
              value: _settings.fontSize,
              min: kReaderFontMin,
              max: kReaderFontMax,
              divisions: (kReaderFontMax - kReaderFontMin).round(),
              label: (v) => v.round().toString(),
              leading: const Text('A', style: TextStyle(fontSize: 15)),
              trailing: const Text('A', style: TextStyle(fontSize: 26)),
              onChanged: (v) =>
                  widget.onChanged(_settings.copyWith(fontSize: v)),
              onChangeEnd: _applyCommitted,
            ),
            const SizedBox(height: 18),
            const SettingsSectionLabel('Giãn dòng'),
            _LocalSlider(
              value: _settings.lineHeight,
              min: kReaderLineHeightMin,
              max: kReaderLineHeightMax,
              // Bước 0.05 cho chỉnh được mượt mà vẫn bám nấc.
              divisions: ((kReaderLineHeightMax - kReaderLineHeightMin) / 0.05)
                  .round(),
              label: (v) => v.toStringAsFixed(2),
              leading: const Icon(Icons.density_small_rounded, size: 20),
              trailing: const Icon(Icons.density_medium_rounded, size: 22),
              onChanged: (v) =>
                  widget.onChanged(_settings.copyWith(lineHeight: v)),
              onChangeEnd: _applyCommitted,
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

/// Slider tự giữ giá trị đang kéo, nên mỗi nấc trượt chỉ rebuild chính nó
/// thay vì build lại toàn bộ sheet cài đặt (palette + danh sách font).
///
/// - [value] là giá trị "cam kết" (đã commit). Khi kéo, state nội bộ lướt theo
///   tay người dùng, [onChanged] bắn ra ngoài để reader xem trước thật (font
///   sống); [onChangeEnd] mới chạy khi nhả tay.
/// - Nếu [value] từ cha đổi khác với state nội bộ (vd khi chọn lại từ nơi khác)
///   thì state được ghì về giá trị cha qua `didUpdateWidget`.
class _LocalSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double) label;
  final Widget leading;
  final Widget trailing;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  const _LocalSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.leading,
    required this.trailing,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  State<_LocalSlider> createState() => _LocalSliderState();
}

class _LocalSliderState extends State<_LocalSlider> {
  late double _local = widget.value;

  @override
  void didUpdateWidget(_LocalSlider old) {
    super.didUpdateWidget(old);
    // Không chép mỗi nấc: chỉ ghì về từ cha khi giá trị cam kết đổi khác (không
    // phải đang kéo). Tránh con tự ghi đè giá trị tay người dùng.
    if (widget.value != old.value && widget.value != _local) {
      _local = widget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 34, child: Center(child: widget.leading)),
        Expanded(
          // Vẫn bám nấc, nhưng giấu các chấm nấc cho thanh trượt sạch mắt.
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 0),
            ),
            child: Slider(
              value: _local.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              divisions: widget.divisions,
              label: widget.label(_local),
              onChanged: (v) {
                setState(() => _local = v); // chỉ build lại slider này
                widget.onChanged(v);
              },
              onChangeEnd: (_) => widget.onChangeEnd(),
            ),
          ),
        ),
        SizedBox(width: 34, child: Center(child: widget.trailing)),
      ],
    );
  }
}
