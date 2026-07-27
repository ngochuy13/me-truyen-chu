import 'package:flutter/widgets.dart';

/// Cỡ giải mã ảnh (pixel) theo kích thước hiển thị × tỉ lệ điểm ảnh màn hình.
///
/// Truyền vào `Image.network(cacheWidth: ...)` để Flutter giải mã ảnh ở đúng cỡ
/// cần hiển thị thay vì full-res — giảm mạnh RAM + thời gian decode, đỡ giật khi
/// cuộn danh sách bìa. Chặn trần để ảnh nguồn nhỏ không bị phóng to vô ích.
int decodeWidth(BuildContext context, double logicalWidth, {int cap = 720}) {
  final px = (logicalWidth * MediaQuery.devicePixelRatioOf(context)).round();
  return px.clamp(1, cap);
}
