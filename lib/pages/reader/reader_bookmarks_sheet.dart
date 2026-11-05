import 'package:flutter/material.dart';

import '../../services/bookmarks.dart';
import '../../services/source/novel_source.dart';
import '../../theme/reader/reader_theme.dart';
import '../../utils/formatters.dart';

/// Sheet dấu trang của truyện đang đọc — chạm để nhảy tới, nút thùng rác để
/// xoá. Nhuộm theo tông nền đang đọc. Trả về dấu trang được chọn, hoặc `null`.
Future<Bookmark?> showReaderBookmarks(
  BuildContext context, {
  required BookmarkStore store,
  required NovelSource source,
  required String bookId,
  required ReaderTheme theme,
}) {
  return showModalBottomSheet<Bookmark>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: theme.bg,
    builder: (_) => ValueListenableBuilder<int>(
      valueListenable: store.revision,
      builder: (context, _, _) => _BookmarkList(
        marks: store.of(source, bookId),
        theme: theme,
        onDelete: (m) => store.remove(source, bookId, m),
      ),
    ),
  );
}

class _BookmarkList extends StatelessWidget {
  final List<Bookmark> marks;
  final ReaderTheme theme;
  final ValueChanged<Bookmark> onDelete;

  const _BookmarkList({
    required this.marks,
    required this.theme,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final onBg = theme.text;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Dấu trang · ${marks.length}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: onBg,
              ),
            ),
          ),
          if (marks.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Text(
                'Chưa có dấu trang. Bấm biểu tượng dấu trang trên thanh tiêu '
                'đề, hoặc nhấn giữ một đoạn văn để đánh dấu.',
                style: TextStyle(color: onBg.withValues(alpha: 0.6)),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.only(bottom: media.viewPadding.bottom + 8),
                itemCount: marks.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: onBg.withValues(alpha: 0.08)),
                itemBuilder: (context, i) => _row(context, marks[i], onBg),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Bookmark m, Color onBg) {
    final chapter = m.chapterName.trim().isEmpty
        ? 'Chương ${m.chapterIndex}'
        : 'Chương ${m.chapterIndex} · ${m.chapterName.trim()}';
    final at = DateTime.fromMillisecondsSinceEpoch(m.createdAt);
    return ListTile(
      onTap: () => Navigator.of(context).pop(m),
      leading: Icon(Icons.bookmark_rounded, color: onBg.withValues(alpha: 0.6)),
      title: Text(
        chapter,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: onBg, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${m.snippet}\n${timeAgo(at)}',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: onBg.withValues(alpha: 0.6)),
      ),
      isThreeLine: true,
      trailing: IconButton(
        tooltip: 'Xoá dấu trang',
        icon: Icon(Icons.delete_outline, color: onBg.withValues(alpha: 0.5)),
        onPressed: () => onDelete(m),
      ),
    );
  }
}
