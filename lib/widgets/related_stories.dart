import 'package:flutter/material.dart';

import '../models/story.dart';
import '../services/api_types.dart';
import '../utils/image_cache.dart';
import 'story_list_tile.dart';
import 'story_section.dart';

/// Dải truyện gợi ý ở trang chi tiết ("Cùng tác giả", "Cùng đăng bởi ...").
///
/// Tự nạp dữ liệu, tự loại truyện đang xem, và **tự ẩn** khi rỗng hoặc lỗi —
/// dải phụ không được làm ồn trang chi tiết. Đổi truyện thì đổi `key` (id nằm
/// trong key) để nạp lại.
class RelatedStories extends StatefulWidget {
  final String title;
  final Future<List<Story>> Function() load;

  /// Truyện đang xem — luôn nằm trong kết quả nên phải loại ra.
  final String excludeId;
  final ValueChanged<Story> onTap;

  /// Mở danh sách đầy đủ (bấm tiêu đề / "Xem thêm").
  final VoidCallback? onSeeAll;

  const RelatedStories({
    super.key,
    required this.title,
    required this.load,
    required this.excludeId,
    required this.onTap,
    this.onSeeAll,
  });

  @override
  State<RelatedStories> createState() => _RelatedStoriesState();
}

class _RelatedStoriesState extends State<RelatedStories> {
  static const double _cardWidth = 124;

  /// Khối chữ dưới bìa (tên 2 dòng + tác giả + điểm/chương + ngày). Là hằng
  /// để cộng vào chiều cao hàng; khi build nhân với text scaler thật để font
  /// hệ thống lớn thì hàng cao theo, không tràn (D8).
  static const double _textBlock = 112;

  List<Story> _stories = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.load();
      if (!mounted) return;
      setState(() {
        _stories = list.where((s) => s.id != widget.excludeId).toList();
      });
      // Prefetch bìa dải related để kéo ngang là thấy ngay, không nháy placeholder.
      prefetchCovers(context, _stories, count: 8);
    } on ApiException {
      // Ẩn dải, giữ nguyên phần còn lại của trang.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) return const SizedBox.shrink();
    // Chiều cao hàng = bìa 3:4 + khối chữ, khối chữ co giãn theo cỡ chữ hệ
    // thống (textScaler) để phóng chữ không tràn khối cố định.
    final rowHeight =
        _cardWidth * 4 / 3 +
        _textBlock * MediaQuery.textScalerOf(context).scale(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: widget.title, onSeeAll: widget.onSeeAll),
        SizedBox(
          height: rowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: _stories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: _cardWidth,
              child: StoryPosterCard(
                story: _stories[i],
                onTap: () => widget.onTap(_stories[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
