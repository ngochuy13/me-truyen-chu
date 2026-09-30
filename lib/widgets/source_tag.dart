import 'package:flutter/material.dart';

import '../services/source/source_registry.dart';
import 'card_badge.dart';

/// Tên nguồn của bản truyện trên thẻ ("Truyện Full", "MeTruyenCV"...).
///
/// Trang chủ, Tìm kiếm và "Đang đọc" trộn truyện từ mọi nguồn đang bật — không
/// ghi ra thì người dùng không biết bấm vào là đọc ở site nào.
///
/// Ẩn khi [sourceId] rỗng: đó là đường một-nguồn (xem `Story.sourceId`), màn
/// hình đã biết nguồn rồi — dán tên đó lên mọi thẻ chỉ là nhiễu.
class SourceTag extends StatelessWidget {
  final String sourceId;

  /// Nền mờ để đọc được khi nằm đè lên ảnh bìa (thẻ dạng lưới).
  final bool onCover;

  const SourceTag({super.key, required this.sourceId, this.onCover = false});

  @override
  Widget build(BuildContext context) {
    // `find` chứ không `byId`: id lạ (nguồn đã gỡ) mà lùi về nguồn mặc định là
    // ghi sai nguồn gốc — thà không ghi.
    final source = SourceRegistry.find(sourceId);
    if (source == null) return const SizedBox.shrink();
    return CardBadge(
      icon: Icons.public_rounded,
      text: source.label,
      semanticsLabel: 'Nguồn ${source.label}',
      onCover: onCover,
    );
  }
}
