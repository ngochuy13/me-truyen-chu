import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/story.dart';
import '../services/epub/epub_download_service.dart';
import '../services/epub/epub_store.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/reader/reader_settings.dart';
import 'download/download_chapter_sheet.dart';
import 'reader/reader_content_service.dart';
import 'reader/reader_epub_loader.dart';
import 'reader/reader_key_handler.dart';
import 'reader/reader_scroll_keeper.dart';
import 'reader/reader_view.dart';

/// Trình đọc chương native: tải + giải mã nội dung ngay trong app, cho phép
/// chỉnh cỡ chữ, chế độ nền và chuyển chương trước/sau.
///
/// Backend mới không trả `next`/`previous` -> ta tải một lần danh sách chương
/// rút gọn (`/chapter/select-list`) để biết chương liền kề.
class ReaderPage extends StatefulWidget {
  final MeTruyenApi api;
  final Prefs prefs;
  final String chapterId;

  /// Truyện đang đọc — mang cả ảnh chụp gọn để ghi vào "Đang đọc" cục bộ.
  final Story book;

  /// Danh sách chương đã tải sẵn ở nơi mở trình đọc (vd trang chi tiết) — dùng
  /// lại để có ngay nút "danh sách chương" mà khỏi gọi API lần nữa. Nguồn nào
  /// có sẵn select-list đầy đủ (metruyenchu) sẽ tự bổ sung khi tải xong.
  final List<Chapter> chapters;

  const ReaderPage({
    super.key,
    required this.api,
    required this.prefs,
    required this.chapterId,
    required this.book,
    this.chapters = const [],
  });

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ScrollController _scroll = ScrollController();

  late String _chapterId = widget.chapterId;
  ChapterContent? _content;

  // Seed từ danh sách đã tải sẵn; select-list (nếu có) sẽ thay bằng bản đầy đủ.
  late List<ChapterNavItem> _nav = widget.chapters
      .map(ChapterNavItem.fromChapter)
      .toList();
  bool _loading = true;
  String? _error;
  late ReaderSettings _settings = widget.prefs.readerSettings;

  /// Settings đang preview khi kéo slider cỡ chữ/giãn dòng — pane text
  /// (ReaderTextPane) lắng nghe cái này nên chỉ nó relayout theo từng
  /// nấc, còn "chrome" (appbar/nav/vùng tap) giữ nguyên. Khởi tạo trong
  /// initState vì [_settings] là late.
  late final ValueNotifier<ReaderSettings> _liveSettings;

  /// Giữ phím cho cả trang đọc: mũi tên trái/phải lật chương, lên/xuống cuộn.
  /// Đặt ở đây (không phải trong build) để node sống suốt vòng đời trang.
  final FocusNode _keyboardFocus = FocusNode(debugLabel: 'reader-keyboard');

  /// Bản epub đã tải (nếu có) — để đọc offline khỏi cần mạng. Nạp một lần.
  late final ReaderEpubLoader _epub = ReaderEpubLoader(
    widget.prefs,
    widget.book,
  );
  LoadedEpub? _offline;
  late final Future<void> _offlineReady = _bootstrapOffline();

  /// Nạp + nhớ nội dung chương (offline-first + cache phiên + prefetch) — tách
  /// logic này khỏi state để reader_page gọn.
  late final ReaderContentService _contentService = ReaderContentService(
    api: widget.api,
    offlineReady: _offlineReady,
    offlineChapter: _offlineChapter,
    isOffline: () => _offline != null,
    mountedOk: () => mounted,
    nextId: () => _nextId,
    prevId: () => _prevId,
  );

  /// Nhớ chỗ đọc dở trong chương; `keeper.ratio` cũng là nguồn của số % trên
  /// thanh tiêu đề — tách riêng để chỉ vẽ lại con số đó, không rebuild cả trang.
  late final ReaderScrollKeeper _keeper;

  /// Chốt chỗ đọc khi app rời tiền cảnh: vuốt về home **không** dispose trình
  /// đọc, mà nhịp ghi 500ms đang treo thì chết theo lúc hệ điều hành treo app.
  late final AppLifecycleListener _lifecycle;

  ReaderTheme get _t => _settings.theme;

  /// Thanh điều hướng dưới (nút Trước/Mục lục/Sau) có hiển thị không — tap
  /// giữa màn hình để ẩn/hiện, kiểu app đọc truyện phổ biến. AppBar giữ hiển
  /// thị luôn vì mang % tiến độ + nút cài đặt.
  bool _chromeVisible = true;

  /// Loại thiết bị của tap gần nhất (từ onTapDown) — `onTap` không còn chi
  /// tiết nên giữ tạm để chỉ nhận tap cảm ứng (desktop giữ nguyên giao diện).
  PointerDeviceKind? _lastTapKind;

  int get _navIndex => _nav.indexWhere((c) => c.id == _chapterId);

  /// Ưu tiên hàng xóm trong select-list (metruyenchu); nếu không có thì dùng
  /// `previous`/`next` trả kèm nội dung (metruyencv).
  String? get _prevId {
    final i = _navIndex;
    if (i > 0) return _nav[i - 1].id;
    return _content?.prevId;
  }

  String? get _nextId {
    final i = _navIndex;
    if (i >= 0 && i < _nav.length - 1) return _nav[i + 1].id;
    return _content?.nextId;
  }

  @override
  void initState() {
    super.initState();
    _liveSettings = ValueNotifier<ReaderSettings>(_settings);
    _keeper = ReaderScrollKeeper(
      controller: _scroll,
      store: widget.prefs.progress,
      source: widget.api.source,
      bookId: widget.book.id,
    );
    _lifecycle = AppLifecycleListener(
      onInactive: _keeper.flush,
      onDetach: _keeper.flush,
    );
    // Hoãn tới sau khung hình đầu: onRead cập nhật ValueNotifier mà tab "Tải
    // xuống" đang lắng nghe; gọi thẳng trong initState (đang lúc build) sẽ gây
    // "setState() called during build" -> vỡ khung hình (màn trắng).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => EpubDownloadService.instance.onRead(
        widget.api.source.id,
        widget.book,
      ),
    );
    _loadNav();
    _load();
    // Làm nóng pipeline offline sớm: bắt đầu mở/giải nén epub (nếu có) ngay từ
    // frame đầu, song song với nav + khung hình — thay vì chỉ chạy khi
    // `ReaderContentService.fetch` gặp `await _offlineReady` rồi mới chờ nó trước lời gọi
    // mạng (cứu độ trễ chương đầu cho người đã tải epub).
    _offlineReady;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _liveSettings.dispose();
    _keeper.dispose();
    _keyboardFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Tap bất kỳ đâu trên màn (cảm ứng) chỉ ẩn/hiện thanh điều hướng dưới — đã
  /// **bỏ** tap mép trái/phải để lật chương (lỡ đụng 2 lần vào màn là nhảy
  /// chương khác, dễ ức chế). Chuyển chương chỉ qua mục lục / nav bar / mũi tên.
  ///
  /// Chỉ nhận tap **chạm** (pointer đơn, không kéo): bàn phím/mouse không
  /// có tap nên desktop giữ nguyên giao diện, và chạm nhầm vào chữ khi đang
  /// cuộn (finger lift sau drag) không kích hoạt nhầm vùng.
  void _handleTapDown(TapDownDetails details) {
    _lastTapKind = details.kind;
  }

  void _handleTap() {
    // Chỉ nhận tap bằng **chạm**: bàn phím/mouse không có tap nên desktop giữ
    // nguyên giao diện. `kind` lấy từ tap-down (onTap không còn chi tiết).
    if (_lastTapKind != PointerDeviceKind.touch) return;
    _toggleChrome();
  }

  /// Bật/tắt thanh UI dưới (tap cảm ứng ở đâu cũng được). Giữ nguyên trạng thái sau lần tap —
  /// giống các app đọc truyện phổ biến (Webtoon, Tapas): tap lại để gọi về.
  void _toggleChrome() => setState(() => _chromeVisible = !_chromeVisible);

  /// Xử lý bàn phím trang đọc (mũi tên lật chương / cuộn) — tách logic phím
  /// ra khỏi state để reader_page gọn.
  late final ReaderKeyHandler _keys = ReaderKeyHandler(
    scroll: _scroll,
    goTo: _goTo,
    prevId: () => _prevId,
    nextId: () => _nextId,
  );

  /// Lần tải select-list đang chạy (nếu có) — mở mục lục ngay sau khi vào reader
  /// sẽ đợi cái này thay vì lấy list chỉ-số-có-chương rồi nháy lên tên sau.
  Future<void>? _navFuture;

  Future<void> _loadNav() {
    // Nguồn không có select-list trả rỗng -> giữ list đã seed từ nơi mở reader.
    return _navFuture ??= _doLoadNav();
  }

  Future<void> _doLoadNav() async {
    try {
      final nav = await widget.api.fetchChapterSelectList(widget.book.id);
      if (nav.isEmpty || !mounted) return;
      setState(() => _nav = _withSeededNames(nav));
    } on ApiException {
      // Không sao — vẫn còn list đã seed (nếu có).
    }
  }

  /// Bản select-list thường chỉ có số chương; ghép tên từ list đã seed (theo id)
  /// để đổi sang bản đầy đủ mà không đánh mất tên chương.
  List<ChapterNavItem> _withSeededNames(List<ChapterNavItem> next) {
    final names = {
      for (final c in _nav)
        if (c.name.isNotEmpty) c.id: c.name,
    };
    if (names.isEmpty) return next;
    return [
      for (final c in next)
        c.name.isEmpty && names[c.id] != null ? c.withName(names[c.id]!) : c,
    ];
  }

  /// Mở epub đã tải (nếu có). Manifest trong epub cũng là danh sách chương đầy
  /// đủ -> seed điều hướng khi offline.
  Future<void> _bootstrapOffline() async {
    final loaded = await _epub.load();
    if (!mounted || loaded == null) return;
    _offline = loaded;
    if (_nav.isEmpty && loaded.manifest.chapters.isNotEmpty) {
      setState(() {
        _nav = [
          for (final c in loaded.manifest.chapters)
            ChapterNavItem(
              id: c.id,
              number: c.index,
              isLocked: c.locked,
              name: c.name,
            ),
        ];
      });
    }
  }

  Future<ChapterContent?> _offlineChapter(String id) async {
    final loaded = _offline;
    if (loaded == null) return null;
    return _epub.chapter(loaded, id);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    ChapterContent? content;
    try {
      content = await _contentService.fetch(_chapterId);
      if (!mounted) return;
      setState(() => _content = content);
      // Nhớ chương vừa đọc trong phiên (kể cả bản offline) để bấm "Sau/Trước"
      // lần tới hiện ngay.
      _contentService.cache(_chapterId, content);
      // Ghi nhận "đang đọc". Facade luôn lưu bản cục bộ rồi mới đẩy lên máy chủ
      // nếu có phiên đăng nhập. Bọc nuốt lỗi vì đọc offline thì lời gọi mạng
      // này có thể hỏng — không được làm sập trang.
      unawaited(
        widget.api
            .recordReading(widget.book, _chapterId, content.index)
            .catchError((_) {}),
      );
      // Prefetch chương kế tiếp: tải trước trong nền để bấm "Sau" là có ngay,
      // không phải chờ mạng + khung xương. Nuốt lỗi — đây chỉ là tối ưu.
      unawaited(_contentService.prefetchNeighbors());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Lỗi tải chương: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    // Phục hồi chỗ đọc dở / đưa chương mới về đầu SAU khi `_loading` về `false`:
    // trước đây gọi trong try (lúc _loading còn true) nên body vẫn là khung
    // xương, ListView chưa gắn -> ReaderScrollKeeper.restore thấy `_alive==false`
    // và return sớm, không `jumpTo(0)`; ScrollController dùng chung giữ nguyên
    // offset chương cũ -> chương mới mở ra lệch ~100px so với đầu bài.
    if (content != null && mounted) {
      // Cố ý không `await`: restore tự chờ một khung hình cho ListView gắn xong.
      unawaited(_keeper.restore(_chapterId));
    }
  }

  /// Rung nhẹ (nơi thiết bị hỗ trợ) khi lật trang — phản hồi vật lý cho thao
  /// tác nối tiếp "Sau/Trước", đọc cảm giác nối mạch hơn. Bỏ qua lặng lẽ trên
  /// máy không có haptic. Chạy bất đồng bộ, không chặn việc lật trang.
  static void _pageTurnFeedback() {
    HapticFeedback.lightImpact();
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

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _goTo(String? id) {
    if (id == null) return;
    _pageTurnFeedback(); // lật trang có xác nhận vật lý
    _keeper.flush(); // chốt tiến độ chương hiện tại trước khi rời đi
    // Chương đã có trong bộ nhớ đệm phiên (đọc rồi hoặc prefetch xong) thì hiện
    // ngay, không nháy khung xương: gắn nội dung luôn, rồi restore chỗ đọc sau.
    final cached = _contentService.get(id);
    setState(() {
      _chapterId = id;
      if (cached != null) {
        _loading = false;
        _error = null;
        _content = cached;
      }
    });
    if (cached != null) {
      // Ghi nhận đang đọc để nút "Đang đọc" vẫn đúng khi chuyển nhanh qua các
      // chương đã cache.
      widget.api
          .recordReading(widget.book, id, cached.index)
          .catchError((_) {});
      unawaited(_keeper.restore(id));
      // Duy trì mạch prefetch: nhảy tới chương đã cache thì kéo luôn chương kế
      // tiếp (bỏ sót ở nhánh này sẽ làm lật chương toàn khung xương xen kẽ).
      unawaited(_contentService.prefetchNeighbors());
      return;
    }
    _load();
  }

  /// Đổi nền/font mà slider cài đặt preview setState cả trang (chrome). Còn
  /// riêng cỡ chữ/giãn dòng thì chỉ pane text tự relayout — không động tới đây.
  void _liveSettingsChanged(ReaderSettings next) {
    if (!mounted) return;
    setState(() => _settings = next);
  }

  /// Nhả tay trên sheet cài đặt: chốt settings đang preview làm giá trị cam kết,
  /// lưu một lần + khôi phục vị trí đọc cho bố cục mới. Thiếu bước này thì đổi
  /// cỡ chữ giữa chương nhảy sang paragraph khác (giữ offset pixel cũ trong khi
  /// layout đã đổi).
  void _settingsCommitted() {
    setState(() => _settings = _liveSettings.value);
    widget.prefs.saveReaderSettings(_settings);
    unawaited(_keeper.restore(_chapterId));
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    // Chỗ đọc dở tính theo pixel nên chỉ đúng với đúng bố cục đang hiển thị.
    _keeper.useLayout(_settings.layoutSignature(readerTextWidth(context)));
    return ReaderView(
      book: widget.book,
      theme: _t,
      content: content,
      chromeVisible: _chromeVisible,
      progressRatio: _keeper.ratio,
      liveSettings: _liveSettings,
      scrollController: _scroll,
      loading: _loading,
      error: _error,
      prevId: _prevId,
      nextId: _nextId,
      keyboardFocus: _keyboardFocus,
      onTapDown: _handleTapDown,
      onTap: _handleTap,
      onKey: _keys.handle,
      onGoTo: _goTo,
      onRetry: _load,
      nav: _nav,
      currentChapterId: _chapterId,
      navHasFuture: _navFuture != null,
      loadNav: _loadNav,
      currentSettings: () => _settings,
      onLiveSettingsChange: _liveSettingsChanged,
      onSettingsCommitted: _settingsCommitted,
      onDownload: _openDownload,
    );
  }
}
