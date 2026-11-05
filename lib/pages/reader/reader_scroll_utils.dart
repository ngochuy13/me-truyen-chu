import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';

/// Cuộn trơn [delta] px (âm = lên), kẹp trong biên cuộn.
///
/// Trả `false` khi đã ở sát biên theo chiều đó (không có gì để cuộn) — nơi gọi
/// dựa vào đó để biết đã chạm đầu/cuối chương. Dùng chung cho phím mũi tên,
/// PageUp/PageDown và chạm mép màn để lật trang.
bool animateScrollBy(ScrollController controller, double delta) {
  if (!controller.hasClients) return false;
  final pos = controller.position;
  final target = (pos.pixels + delta).clamp(
    pos.minScrollExtent,
    pos.maxScrollExtent,
  );
  if (target == pos.pixels) return false;
  pos.animateTo(target, duration: AppMotion.sheet, curve: AppMotion.enter);
  return true;
}
