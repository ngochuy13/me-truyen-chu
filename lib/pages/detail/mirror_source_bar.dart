import 'package:flutter/material.dart';

import '../../models/story.dart';
import '../../services/source/source_registry.dart';
import '../../theme/tokens.dart';
import '../../widgets/pill_choice.dart';

/// Dải chọn nguồn khi cùng một bộ truyện có mặt ở nhiều nguồn.
///
/// Các site clone chép chung một kho, nên trang chủ gộp chúng thành một thẻ.
/// Người dùng vẫn cần đổi được nguồn ngay tại đây: nguồn đang xem có thể thiếu
/// chương mới, chết giữa chừng, hoặc bản dịch xấu — mà truyện thì vẫn nằm
/// nguyên ở nguồn bên cạnh.
///
/// Tự ẩn khi truyện chỉ có một nguồn.
class MirrorSourceBar extends StatelessWidget {
  /// Bản đang xem — [Story.mirrors] là các bản ở nguồn khác.
  final Story story;

  /// Chọn một bản khác để đọc. Trả về đúng [Story] của nguồn được chọn.
  final ValueChanged<Story> onPick;

  const MirrorSourceBar({
    super.key,
    required this.story,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    if (story.mirrors.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.layers_outlined, size: 13, color: palette.textFaint),
              const SizedBox(width: 5),
              Text(
                'Truyện này có ở ${story.sourceCount} nguồn',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: palette.textFaint),
              ),
            ],
          ),
          const SizedBox(height: 6),
          PillBar(
            children: [
              PillChoice(
                label: _labelOf(story.sourceId),
                selected: true,
                onTap: () {}, // đang ở nguồn này rồi
              ),
              for (final mirror in story.mirrors)
                PillChoice(
                  label: _labelOf(mirror.sourceId),
                  selected: false,
                  onTap: () => onPick(mirror),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Nhãn nguồn. Id rỗng = bản của nguồn đang đăng nhập (đường một-nguồn cũ),
  /// `SourceRegistry.byId` tự lùi về nguồn mặc định.
  static String _labelOf(String sourceId) =>
      SourceRegistry.byId(sourceId).label;
}
