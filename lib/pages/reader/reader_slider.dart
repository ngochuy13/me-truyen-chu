import 'package:flutter/material.dart';

/// Slider tự giữ giá trị đang kéo, nên mỗi nấc trượt chỉ rebuild chính nó
/// thay vì build lại toàn bộ sheet cài đặt (palette + danh sách font).
///
/// - [value] là giá trị "cam kết" (đã commit). Khi kéo, state nội bộ lướt theo
///   tay người dùng, [onChanged] bắn ra ngoài để reader xem trước thật (font
///   sống); [onChangeEnd] mới chạy khi nhả tay.
/// - Nếu [value] từ cha đổi khác với state nội bộ (vd khi chọn lại từ nơi khác)
///   thì state được ghì về giá trị cha qua `didUpdateWidget`.
class ReaderSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double) label;
  final Widget leading;
  final Widget trailing;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  const ReaderSlider({
    super.key,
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
  State<ReaderSlider> createState() => _ReaderSliderState();
}

class _ReaderSliderState extends State<ReaderSlider> {
  late double _local = widget.value;

  @override
  void didUpdateWidget(ReaderSlider old) {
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
