import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../theme/reader/reader_settings.dart';
import '../../theme/tokens.dart';

/// Trượt [child] ra khỏi màn ([hiddenOffset]) khi ẩn; lúc ẩn không nhận chạm.
class ReaderSlide extends StatelessWidget {
  final bool visible;
  final Offset hiddenOffset;
  final Widget child;

  const ReaderSlide({
    super.key,
    required this.visible,
    required this.hiddenOffset,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : hiddenOffset,
        duration: AppMotion.sheet,
        curve: AppMotion.enter,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: AppMotion.sheet,
          child: child,
        ),
      ),
    );
  }
}

/// Vạch tiến độ 2px theo vị trí đọc trong chương — nghe [ratio] (cũng là nguồn
/// số % trên thanh tiêu đề) nên không rebuild cả trang.
class ReaderProgressLine extends StatelessWidget {
  final ValueListenable<double> ratio;
  final Color color;

  const ReaderProgressLine({
    super.key,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: ratio,
      builder: (context, p, _) => IgnorePointer(
        child: SizedBox(
          width: double.infinity,
          height: 2,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: p,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}

/// Độ sáng trong app: phủ một lớp tối lên cả trang (chạy mọi nền tảng, không
/// đụng độ sáng hệ thống). Nghe [settings] đang preview để kéo slider là thấy.
class ReaderDimLayer extends StatelessWidget {
  final ValueListenable<ReaderSettings> settings;

  const ReaderDimLayer({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<ReaderSettings>(
        valueListenable: settings,
        builder: (context, s, _) {
          final dim = 1 - s.brightness;
          if (dim <= 0) return const SizedBox.shrink();
          return ColoredBox(color: Colors.black.withValues(alpha: dim));
        },
      ),
    );
  }
}
