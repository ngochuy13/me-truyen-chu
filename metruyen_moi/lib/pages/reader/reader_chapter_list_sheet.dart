import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../theme/reader/reader_theme.dart';

/// Danh sách chương ngay trong trình đọc: mở ra là nhảy thẳng tới chương đang
/// đọc, chạm một chương để chuyển.
///
/// Nhuộm theo tông nền đang đọc (không theo theme chung của app) để không chói
/// mắt khi đang đọc nền tối. Trả về id chương được chọn, hoặc `null` nếu đóng.
Future<String?> showReaderChapterList(
  BuildContext context, {
  required List<ChapterNavItem> nav,
  required String currentId,
  required ReaderTheme theme,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _ReaderChapterListSheet(
      nav: nav,
      currentId: currentId,
      theme: theme,
    ),
  );
}

/// Cao mỗi hàng — cố định để tính đúng chỗ cuộn tới chương đang đọc mà không
/// phải dựng cả nghìn hàng.
const double _kRowExtent = 56;

class _ReaderChapterListSheet extends StatefulWidget {
  final List<ChapterNavItem> nav;
  final String currentId;
  final ReaderTheme theme;

  const _ReaderChapterListSheet({
    required this.nav,
    required this.currentId,
    required this.theme,
  });

  @override
  State<_ReaderChapterListSheet> createState() =>
      _ReaderChapterListSheetState();
}

class _ReaderChapterListSheetState extends State<_ReaderChapterListSheet> {
  late final ScrollController _scroll;
  late final int _currentIndex =
      widget.nav.indexWhere((c) => c.id == widget.currentId);

  @override
  void initState() {
    super.initState();
    // Đặt tạm chương đang đọc lên đầu; canh giữa lại sau khi biết chiều cao.
    _scroll = ScrollController(
      initialScrollOffset: _currentIndex < 0 ? 0 : _currentIndex * _kRowExtent,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerCurrent());
  }

  /// Kéo chương đang đọc về giữa khung nhìn cho dễ thấy.
  void _centerCurrent() {
    if (_currentIndex < 0 || !_scroll.hasClients) return;
    final viewport = _scroll.position.viewportDimension;
    final target =
        (_currentIndex + 0.5) * _kRowExtent - viewport / 2;
    _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final onBg = widget.theme.text;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(theme: widget.theme, count: widget.nav.length),
          Divider(height: 1, color: onBg.withValues(alpha: 0.08)),
          Flexible(
            child: Scrollbar(
              controller: _scroll,
              child: ListView.builder(
                controller: _scroll,
                itemExtent: _kRowExtent,
                padding: EdgeInsets.only(bottom: media.viewPadding.bottom + 8),
                itemCount: widget.nav.length,
                itemBuilder: (context, i) {
                  final item = widget.nav[i];
                  return _ChapterRow(
                    item: item,
                    theme: widget.theme,
                    isCurrent: i == _currentIndex,
                    onTap: () => Navigator.of(context).pop(item.id),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final ReaderTheme theme;
  final int count;
  const _Header({required this.theme, required this.count});

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: onBg.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Danh sách chương',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: onBg,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$count chương',
                style: TextStyle(
                  fontSize: 13,
                  color: onBg.withValues(alpha: 0.5),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Đóng',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: onBg.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  final ChapterNavItem item;
  final ReaderTheme theme;
  final bool isCurrent;
  final VoidCallback onTap;

  const _ChapterRow({
    required this.item,
    required this.theme,
    required this.isCurrent,
    required this.onTap,
  });

  /// "Chương N" ở trên, tên chương ở dưới. Nếu tên đã tự mang chữ "Chương"
  /// (vài nguồn nhét sẵn số vào tên) thì dùng luôn tên cho khỏi lặp.
  Widget _title(Color onBg) {
    final name = item.name.trim();
    final nameLeadsWithLabel = name.toLowerCase().startsWith('chương');
    final primary = name.isNotEmpty && nameLeadsWithLabel
        ? name
        : 'Chương ${item.number}';
    final secondary = name.isEmpty || nameLeadsWithLabel ? null : name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          primary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            color: onBg.withValues(alpha: isCurrent ? 1 : 0.9),
          ),
        ),
        if (secondary != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              secondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: onBg.withValues(alpha: isCurrent ? 0.7 : 0.55),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: isCurrent ? onBg.withValues(alpha: 0.08) : null,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: onBg.withValues(alpha: isCurrent ? 0.16 : 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${item.number}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: onBg.withValues(alpha: isCurrent ? 1 : 0.8),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: _title(onBg)),
            if (isCurrent)
              Text(
                'Đang đọc',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: onBg.withValues(alpha: 0.55),
                ),
              )
            else if (item.isLocked)
              Icon(
                Icons.lock_outline,
                size: 18,
                color: onBg.withValues(alpha: 0.4),
              ),
          ],
        ),
      ),
    );
  }
}
