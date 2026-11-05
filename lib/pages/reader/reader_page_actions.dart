part of '../reader_page.dart';

/// Các thao tác từ thanh tiêu đề / menu / nhấn giữ đoạn văn của trình đọc —
/// tách khỏi `reader_page.dart` cho phần vòng đời + nạp chương gọn mắt.
extension _ReaderPageActions on _ReaderPageState {
  ReaderMenuActions get _menuActions => ReaderMenuActions(
    download: _openDownload,
    addBookmark: () => _addBookmark(),
    openBookmarks: _openBookmarks,
    toggleAutoScroll: _toggleAutoScroll,
    openContentRules: _openContentRules,
  );

  void _snack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), action: action));
  }

  /// Mở sheet chọn số chương rồi đẩy lượt tải thủ công vào hàng đợi.
  ///
  /// Anchor = chương **đang đọc** (chương hiển thị trong pane), nên "Tải 50
  /// chương" khi đang ở chương 50 sẽ tải 50..99. Phải `_loadNav()` trước để có
  /// danh sách chương đầy đủ (nguồn có select-list) — không thì chỉ là số chương
  /// seed ít ỏi, chương mới bị cắt mất.
  Future<void> _openDownload() async {
    await _loadNav();
    if (!mounted) return;
    final anchor =
        _content?.index ?? (_navIndex >= 0 ? _nav[_navIndex].number : 1);
    final lastIndex = _nav.isEmpty
        ? widget.book.chapterCount
        : _nav.last.number;
    final count = await showDownloadChapterSheet(
      context,
      anchor: anchor,
      lastIndex: lastIndex,
      bookName: widget.book.name,
    );
    if (count == null || !mounted) return;
    final queued = EpubDownloadService.instance.downloadChapters(
      sourceId: widget.api.source.id,
      book: widget.book,
      fromIndex: anchor,
      count: count,
    );
    _snack(
      queued
          ? 'Đã cho $count chương (từ chương $anchor) vào hàng đợi tải.'
          : 'Truyện này đang được tải rồi.',
    );
  }

  /// Đặt dấu trang ở đoạn [paragraph], hoặc đoạn đang ở đầu màn.
  Future<void> _addBookmark([int? paragraph]) async {
    final content = _content;
    if (content == null) return;
    final mark = await _bookmarks.add(
      content,
      paragraph: paragraph,
      // Thanh tiêu đề đang hiện thì che mất mấy dòng đầu — bỏ qua dải đó.
      topInset: _chromeVisible ? _topInset : _statusInset,
    );
    if (mark == null) return _snack('Chưa xác định được vị trí để đánh dấu.');
    _snack(
      'Đã đánh dấu: ${mark.snippet}',
      action: SnackBarAction(label: 'Xem', onPressed: _openBookmarks),
    );
  }

  Future<void> _openBookmarks() async {
    final mark = await showReaderBookmarks(
      context,
      store: widget.prefs.bookmarks,
      source: widget.api.source,
      bookId: widget.book.id,
      theme: _t,
    );
    if (mark == null || !mounted) return;
    await _bookmarks.prepareJump(mark);
    if (!mounted) return;
    if (mark.chapterId == _chapterId) {
      unawaited(_keeper.restore(_chapterId));
      return;
    }
    _goTo(mark.chapterId);
  }

  void _toggleAutoScroll() {
    _auto.toggle();
    // Bật tự cuộn thì dọn thanh công cụ cho đọc toàn màn; viên điều khiển tự
    // cuộn vẫn nổi ở đáy.
    if (_auto.active && _chromeVisible) _setChrome(false);
  }

  void _openContentRules() {
    Navigator.of(
      context,
    ).push(ContentRulesPage.route(widget.prefs.contentRules));
  }

  Future<void> _onParagraphLongPress(int index) async {
    final content = _content;
    if (content == null || index >= content.paragraphs.length) return;
    final text = content.paragraphs[index];
    final action = await showParagraphMenu(context, paragraph: text, theme: _t);
    if (action == null || !mounted) return;
    switch (action) {
      case ParagraphAction.bookmark:
        await _addBookmark(index);
      case ParagraphAction.filter:
        await _addRuleFrom(text);
      case ParagraphAction.copy:
        await Clipboard.setData(ClipboardData(text: text));
        _snack('Đã sao chép đoạn văn.');
    }
  }

  /// Thêm quy tắc lọc với sẵn đoạn vừa chọn — người dùng tỉa lại cho đúng cụm
  /// rác. Lưu xong là chương đang mở tự lọc lại (nghe `revision`).
  Future<void> _addRuleFrom(String text) async {
    final rule = await showContentRuleDialog(context, prefillFind: text);
    if (rule == null) return;
    await widget.prefs.contentRules.upsert(rule);
    _snack(
      'Đã thêm quy tắc lọc — áp cho mọi truyện.',
      action: SnackBarAction(label: 'Quản lý', onPressed: _openContentRules),
    );
  }
}
