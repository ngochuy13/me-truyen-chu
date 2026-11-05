import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../models/chapter_content.dart';
import '../../models/story.dart';
import '../../theme/reader/reader_theme.dart';

/// Các hành động trên thanh tiêu đề trình đọc — gom lại để [ReaderTopBar] và
/// `ReaderView` không phải kéo theo cả dãy callback rời.
class ReaderMenuActions {
  /// `null` = ẩn nút tải (vd đang đọc bản offline).
  final VoidCallback? download;
  final VoidCallback addBookmark;
  final VoidCallback openBookmarks;
  final VoidCallback toggleAutoScroll;
  final VoidCallback openContentRules;

  const ReaderMenuActions({
    this.download,
    required this.addBookmark,
    required this.openBookmarks,
    required this.toggleAutoScroll,
    required this.openContentRules,
  });
}

enum _MenuItem { bookmarks, autoScroll, contentRules }

/// Thanh tiêu đề của trình đọc: tên truyện, "Chương N · Tên" + % tiến độ, và
/// các nút thao tác.
class ReaderTopBar extends StatelessWidget {
  final Story book;
  final ReaderTheme theme;
  final ChapterContent? content;
  final ValueListenable<double> progressRatio;
  final ReaderMenuActions actions;
  final VoidCallback onOpenSettings;

  const ReaderTopBar({
    super.key,
    required this.book,
    required this.theme,
    required this.content,
    required this.progressRatio,
    required this.actions,
    required this.onOpenSettings,
  });

  /// Nhãn chương trên thanh tiêu đề: "Chương N · Tên". Nếu tên đã tự mang sẵn
  /// chữ "Chương" thì dùng luôn tên cho khỏi lặp; tên rỗng thì chỉ hiện số.
  static String chapterLabel(ChapterContent c) {
    final name = c.name.trim();
    if (name.isEmpty) return 'Chương ${c.index}';
    if (name.toLowerCase().startsWith('chương')) return name;
    return 'Chương ${c.index} · $name';
  }

  void _onMenu(_MenuItem item) {
    switch (item) {
      case _MenuItem.bookmarks:
        actions.openBookmarks();
      case _MenuItem.autoScroll:
        actions.toggleAutoScroll();
      case _MenuItem.contentRules:
        actions.openContentRules();
    }
  }

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    final content = this.content;
    return AppBar(
      backgroundColor: theme.bg,
      foregroundColor: onBg,
      surfaceTintColor: Colors.transparent,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            book.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: onBg),
          ),
          if (content != null) _subtitle(content, onBg),
        ],
      ),
      actions: [
        if (actions.download != null)
          IconButton(
            tooltip: 'Tải chương về',
            onPressed: actions.download,
            icon: const Icon(Icons.download_outlined),
          ),
        IconButton(
          tooltip: 'Đánh dấu trang',
          onPressed: content == null ? null : actions.addBookmark,
          icon: const Icon(Icons.bookmark_add_outlined),
        ),
        IconButton(
          tooltip: 'Cài đặt hiển thị',
          onPressed: onOpenSettings,
          icon: const Icon(Icons.settings_outlined),
        ),
        PopupMenuButton<_MenuItem>(
          tooltip: 'Thêm',
          onSelected: _onMenu,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: _MenuItem.bookmarks,
              child: ListTile(
                leading: Icon(Icons.bookmarks_outlined),
                title: Text('Dấu trang'),
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.autoScroll,
              child: ListTile(
                leading: Icon(Icons.slow_motion_video_outlined),
                title: Text('Tự cuộn'),
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.contentRules,
              child: ListTile(
                leading: Icon(Icons.filter_alt_outlined),
                title: Text('Lọc nội dung'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _subtitle(ChapterContent content, Color onBg) {
    return Row(
      children: [
        Expanded(
          child: Text(
            chapterLabel(content),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.normal,
              color: onBg.withValues(alpha: 0.6),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<double>(
          valueListenable: progressRatio,
          builder: (context, p, _) => Text(
            '${(p * 100).round()}%',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: onBg.withValues(alpha: 0.5),
            ),
          ),
        ),
      ],
    );
  }
}
