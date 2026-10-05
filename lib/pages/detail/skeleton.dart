import 'package:flutter/material.dart';

import '../../widgets/skeleton.dart' as common;

/// Khung xương cho khối danh sách chương lúc tải trang đầu.
class ChapterListSkeleton extends StatelessWidget {
  const ChapterListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return common.SkeletonPulse(
      child: Column(
        children: const [
          common.SkeletonBox(width: 110, height: 16),
          SizedBox(height: 14),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 12),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 12),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 12),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 12),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ],
      ),
    );
  }
}

/// Khung xương cho thanh đọc dưới trang chi tiết lúc chapters đang tải — giữ
/// nguyên chiều cao 2-nút để khi nút đọc thật tới thì layout không nhảy.
class ReadBarSkeleton extends StatelessWidget {
  const ReadBarSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return common.SkeletonPulse(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 8),
          common.SkeletonBox(
            height: 46,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ],
      ),
    );
  }
}
