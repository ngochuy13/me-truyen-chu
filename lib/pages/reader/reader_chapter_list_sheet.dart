import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../theme/reader/reader_theme.dart';
import 'reader_chapter_row.dart';
import 'reader_chapter_search.dart';
import 'reader_chapter_search_field.dart';

/// Danh sách chương ngay trong trình đọc: mở ra là nhảy thẳng tới chương đang
/// đọc, chạm một chương để chuyển; ô tìm lọc theo số hoặc tên chương.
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
    builder: (_) =>
        _ReaderChapterListSheet(nav: nav, currentId: currentId, theme: theme),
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
  final TextEditingController _search = TextEditingController();
  late final int _currentIndex = widget.nav.indexWhere(
    (c) => c.id == widget.currentId,
  );

  /// Mục lục đang hiện — cả danh sách, hoặc kết quả của ô tìm.
  late List<ChapterNavItem> _shown = widget.nav;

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
    final target = (_currentIndex + 0.5) * _kRowExtent - viewport / 2;
    _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
  }

  void _onQuery(String query) {
    setState(() => _shown = searchChapters(widget.nav, query));
    if (_scroll.hasClients) _scroll.jumpTo(0);
    // Xoá trắng ô tìm -> về lại đúng chỗ chương đang đọc.
    if (query.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centerCurrent());
    }
  }

  /// Enter: gõ đúng một số chương thì nhảy thẳng; còn lại lấy kết quả đầu.
  void _onSubmit(String query) {
    final target =
        chapterByNumber(widget.nav, query) ??
        (_shown.isEmpty || query.trim().isEmpty ? null : _shown.first);
    if (target != null) Navigator.of(context).pop(target.id);
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final onBg = widget.theme.text;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.8),
      child: Padding(
        // Bàn phím bật lên thì đẩy cả sheet lên theo, ô tìm không bị che.
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Header(theme: widget.theme, count: widget.nav.length),
            ChapterSearchField(
              controller: _search,
              theme: widget.theme,
              onChanged: _onQuery,
              onSubmitted: _onSubmit,
            ),
            Divider(height: 1, color: onBg.withValues(alpha: 0.08)),
            Flexible(child: _list(media)),
          ],
        ),
      ),
    );
  }

  Widget _list(MediaQueryData media) {
    if (_shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Không thấy chương nào khớp',
          style: TextStyle(color: widget.theme.text.withValues(alpha: 0.55)),
        ),
      );
    }
    return Scrollbar(
      controller: _scroll,
      child: ListView.builder(
        controller: _scroll,
        itemExtent: _kRowExtent,
        padding: EdgeInsets.only(bottom: media.viewPadding.bottom + 8),
        itemCount: _shown.length,
        itemBuilder: (context, i) {
          final item = _shown[i];
          return ReaderChapterRow(
            item: item,
            theme: widget.theme,
            isCurrent: item.id == widget.currentId,
            onTap: () => Navigator.of(context).pop(item.id),
          );
        },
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
              // Flexible + ellipsis: cỡ chữ trợ năng lớn không được làm tràn
              // hàng tiêu đề (nút Đóng luôn giữ chỗ).
              Flexible(
                child: Text(
                  'Danh sách chương',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: onBg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$count chương',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: onBg.withValues(alpha: 0.5),
                  ),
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
