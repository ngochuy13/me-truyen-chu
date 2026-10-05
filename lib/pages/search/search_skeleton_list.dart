import 'package:flutter/material.dart';

import '../../widgets/skeleton.dart';

/// Khung xương cho kết quả tìm kiếm lúc đợi kết quả đầu tiên.
class SearchSkeletonList extends StatelessWidget {
  const SearchSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: const [
          StoryListTileSkeleton(),
          SizedBox(height: 10),
          StoryListTileSkeleton(),
          SizedBox(height: 10),
          StoryListTileSkeleton(),
          SizedBox(height: 10),
          StoryListTileSkeleton(),
        ],
      ),
    );
  }
}
