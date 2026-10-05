import 'package:flutter/material.dart';

import '../../widgets/skeleton.dart';
import 'reader_para.dart';

/// Khung xương cho nội dung chương lúc đang tải — vài dòng văn giả theo độ rộng
/// khác nhau, tông theo nền trình đọc ([onBg] = màu chữ bị làm trong suốt) để
/// không lệch với nền văn bản sáng/tối của người dùng.
class ReaderSkeleton extends StatelessWidget {
  final Color onBg;
  const ReaderSkeleton({super.key, required this.onBg});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 40),
        children: [
          ReaderPara(opacity: onBg, width: 180, height: 22),
          const SizedBox(height: 28),
          for (final w in const [
            290.0,
            380.0,
            340.0,
            300.0,
            370.0,
            320.0,
            350.0,
            280.0,
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ReaderPara(opacity: onBg, width: w, height: 14),
            ),
        ],
      ),
    );
  }
}
