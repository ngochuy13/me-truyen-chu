import 'package:flutter/material.dart';

/// Hero **thu gọn** khi cuộn: ghim đầu trang, khi người dùng cuộn xuống thì
/// co dần từ đủ cao về 0 kèm fade + lênh nhẹ lên trên — danh sách chiếm
/// trọn màn hình mà không bị cắt đột ngột như block cố định. Cuộn lên thì
/// hero hiện lại y nguyên.
class CollapsingHeroDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  const CollapsingHeroDelegate({required this.child, required this.height});

  @override
  double get minExtent => 0;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final progress = (shrinkOffset / height).clamp(0.0, 1.0);
    // Giữ opacity đến 2/3 độ co rồi mới fade nhanh — hero không "chết dần"
    // mà vẫn nguyên hình đến sát cuối, đúng nhịp cuộn.
    final fade = reduce ? 1.0 : 1.0 - Curves.easeIn.transform(progress);
    return ClipRect(
      child: Opacity(
        opacity: fade,
        child: Transform.translate(
          offset: Offset(0, reduce ? 0 : -progress * 24),
          // OverflowBox giữ con ở chiều cao full khi header co lại: SliverPersistentHeader
          // truyền maxHeight = maxExtent - shrinkOffset, nếu để Column bị bóp theo thì nó
          // overflow (nội dung cố định ~198px). OverflowBox rót constraint cao cố định để con
          // layout ở kích thước tự nhiên, phần bị co được ClipRect cắt dần – hero co mượt, hết lỗi.
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: height,
            maxHeight: height,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(CollapsingHeroDelegate oldDelegate) =>
      child != oldDelegate.child || height != oldDelegate.height;
}
