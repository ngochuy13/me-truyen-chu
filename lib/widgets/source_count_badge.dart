import 'package:flutter/material.dart';

import 'card_badge.dart';

/// Huy hiệu "N nguồn" trên thẻ truyện.
///
/// Trang chủ gom mọi nguồn đang bật, mà các site clone chép chung một kho: cùng
/// một bộ truyện có mặt ở cả chục nguồn. Chúng được gộp thành một thẻ, và huy
/// hiệu này là chỗ duy nhất nói ra chuyện đó — bấm vào thẻ, trang chi tiết cho
/// chọn đọc ở nguồn nào.
///
/// Ẩn hẳn khi chỉ có một nguồn: "1 nguồn" dán trên mọi thẻ là nhiễu, không phải
/// thông tin.
class SourceCountBadge extends StatelessWidget {
  /// Số nguồn đang có truyện này (xem `Story.sourceCount`).
  final int count;

  /// Nền mờ để đọc được khi nằm đè lên ảnh bìa (thẻ dạng lưới).
  final bool onCover;

  const SourceCountBadge({
    super.key,
    required this.count,
    this.onCover = false,
  });

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();
    return CardBadge(
      icon: Icons.layers_outlined,
      text: '$count nguồn',
      semanticsLabel: 'Có ở $count nguồn',
      onCover: onCover,
    );
  }
}
