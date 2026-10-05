import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'story_list_tile.dart';

/// Một khối xương nhấp nháy chung cho cả màn — đóng vai "scope" để các
/// [SkeletonBox] bên trong đọc chung một [AnimationController] thay vì mỗi box
/// mở một ticker riêng (đốt CPU khi loading một danh sách dài). Tôn trọng
/// reduce-motion: tắt hẳn nhấp nháy, giữ khung xương đứng yên.
class SkeletonPulse extends StatefulWidget {
  final Widget child;
  const SkeletonPulse({super.key, required this.child});

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: AppMotion.pulse,
      lowerBound: 0.35,
      upperBound: 0.75,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final skip = MediaQuery.disableAnimationsOf(context);
    if (!skip && !_running) {
      _running = true;
      _ctrl.repeat(reverse: true);
    } else if (skip && _running) {
      _running = false;
      _ctrl.stop();
      _ctrl.value = 1;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SkeletonPulseScope(
      animation: _running ? _ctrl : null,
      child: widget.child,
    );
  }
}

class SkeletonPulseScope extends InheritedWidget {
  final Animation<double>? animation;
  const SkeletonPulseScope({
    super.key,
    required this.animation,
    required super.child,
  });

  static Animation<double>? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<SkeletonPulseScope>()
      ?.animation;

  @override
  bool updateShouldNotify(SkeletonPulseScope oldWidget) =>
      animation != oldWidget.animation;
}

/// Bộ khung tải (skeleton/shimmer) thay cho vòng quay đặc cả màn hình lúc lần
/// đầu chưa có dữ liệu. Vẽ các khối nền phẳng theo tông [AppPalette.cardBg]
/// (cùng system "Grid"), nhấp nháy nhẹ bằng opacity để gợi "đang tải" mà không
/// cần thêm dependency shimmer. Giữ dáng y hệt card/danh sách thật để khi dữ
/// liệu về không bị nhảy layout.

/// Một khối xương: hình chữ nhật bo góc, màu nền card, opacity nhấp nháy.
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 14,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final base = context.palette.cardBg;
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: base,
        borderRadius: borderRadius ?? BorderRadius.circular(AppControl.radius),
      ),
    );
    final anim = SkeletonPulseScope.of(context);
    return anim == null ? box : FadeTransition(opacity: anim, child: box);
  }
}

/// Khối xương cho ảnh bìa (tỉ lệ 3:4) — giữ nguyên mã màu placeholder bìa để
/// khi đổi từ skeleton sang ảnh thật không đổi tông.
class CoverSkeleton extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const CoverSkeleton({
    super.key,
    this.width,
    this.height,
    this.radius = AppControl.radius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: const CoverSkeletonBody(),
      ),
    );
  }
}

/// Phần nền bìa của [CoverSkeleton] — tách để dùng độc lập khi cần AspectRatio
/// do cha quyết định (lưới).
class CoverSkeletonBody extends StatelessWidget {
  const CoverSkeletonBody({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHighest, scheme.surfaceContainerHigh],
        ),
      ),
      child: Icon(Icons.menu_book_rounded, color: scheme.outline, size: 24),
    );
  }
}

/// Khung cho một dòng [StoryListTile] khi chưa có dữ liệu.
class StoryListTileSkeleton extends StatelessWidget {
  /// Cỡ bìa + đệm phải khớp thẻ thật, không thì khung xương nhảy một nấc khi
  /// dữ liệu về. Xem [StoryListTile.coverWidth] / [StoryListTile.coverWidthLarge].
  final double cover;
  final EdgeInsets padding;

  const StoryListTileSkeleton({
    super.key,
    this.cover = StoryListTile.coverWidth,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      // Tông nền card, bo góc — dáng như GlassCard nhưng không cần hành vi chạm.
      decoration: BoxDecoration(
        color: context.palette.cardBg.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppControl.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoverSkeleton(
            width: cover,
            height: StoryListTile.coverHeight(cover),
            radius: AppControl.radius,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 200, height: 16),
                SizedBox(height: 8),
                SkeletonBox(width: 120, height: 12),
                SizedBox(height: 14),
                SkeletonBox(width: 90, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung cho một ô lưới [StoryPosterCard] (desktop).
class StoryGridSkeleton extends StatelessWidget {
  const StoryGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppControl.cardRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bìa chiếm phần trên, giữ cùng tỉ lệ 3:4 như card thật.
          const AspectRatio(aspectRatio: 3 / 4, child: CoverSkeletonBody()),
          const SizedBox(height: 8),
          const SkeletonBox(width: double.infinity, height: 15),
          const SizedBox(height: 7),
          const SkeletonBox(width: 90, height: 12),
          const Spacer(),
          const SkeletonBox(width: double.infinity, height: 12),
        ],
      ),
    );
  }
}

/// Khung cho toàn trang chủ (hero + vài dòng danh sách) lúc lần đầu.
///
/// [columns] 1 -> dòng thẻ ngang; nhiều -> lưới thẻ dọc (khớp [StoryPosterCard]).
class HomeSkeleton extends StatelessWidget {
  final int columns;
  const HomeSkeleton({super.key, this.columns = 1});

  /// Một dòng xương — cùng cỡ bìa với thẻ thật ở trang chủ để list không nhảy.
  static const _row = StoryListTileSkeleton(
    cover: StoryListTile.coverWidthLarge,
  );

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(child: _build(context));
  }

  Widget _build(BuildContext context) {
    if (columns > 1) {
      return GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          childAspectRatio: 0.52,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
        ),
        itemCount: columns * 3,
        itemBuilder: (_, _) => const StoryGridSkeleton(),
      );
    }
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      children: const [
        // Hero carousel — khối lớn bo góc như _HeroCard.
        SkeletonBox(
          height: 176,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        SizedBox(height: 18),
        SkeletonBox(width: 120, height: 16),
        SizedBox(height: 12),
        _row,
        SizedBox(height: 10),
        _row,
        SizedBox(height: 10),
        _row,
        SizedBox(height: 10),
        _row,
      ],
    );
  }
}

/// Khung cho trang chi tiết truyện (header + danh sách chương).
class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: const [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CoverSkeleton(width: 130, height: 180),
              SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: double.infinity, height: 20),
                    SizedBox(height: 10),
                    SkeletonBox(width: 150, height: 14),
                    SizedBox(height: 26),
                    SkeletonBox(
                      width: 100,
                      height: 40,
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 24),
          SkeletonBox(width: 110, height: 16),
          SizedBox(height: 12),
          SkeletonBox(
            height: 54,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 14),
          SkeletonBox(
            height: 54,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 14),
          SkeletonBox(
            height: 54,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          SizedBox(height: 14),
          SkeletonBox(
            height: 54,
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ],
      ),
    );
  }
}
