import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/story.dart';
import '../services/epub/epub_download_service.dart';
import '../services/content_filter.dart';
import '../services/epub/epub_store.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/reader/reader_settings.dart';
import 'content_rules/content_rule_dialog.dart';
import 'content_rules/content_rules_page.dart';
import 'download/download_chapter_sheet.dart';
import 'reader/reader_auto_scroller.dart';
import 'reader/reader_bookmark_controller.dart';
import 'reader/reader_bookmarks_sheet.dart';
import 'reader/reader_content_service.dart';
import 'reader/reader_epub_loader.dart';
import 'reader/reader_key_handler.dart';
import 'reader/reader_paragraph_menu.dart';
import 'reader/reader_paragraph_tracker.dart';
import 'reader/reader_screen_guard.dart';
import 'reader/reader_scroll_keeper.dart';
import 'reader/reader_scroll_utils.dart';
import 'reader/reader_text_pane.dart';
import 'reader/reader_view.dart';

part 'reader/reader_page_actions.dart';
part 'reader/reader_page_gestures.dart';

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

  /// Nội dung chương như nguồn trả về, và bản đã qua bộ lọc chữ rác — giữ bản
  /// thô để sửa quy tắc lọc là lọc lại ngay, không phải tải lại chương.
  ChapterContent? _raw;
  ChapterContent? _content;
  late ContentFilter _filter = widget.prefs.contentRules.filter;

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

  /// Thanh trên + dưới có hiển thị không — chạm giữa màn để ẩn/hiện (đọc
  /// toàn màn hình, ẩn luôn thanh hệ thống trên điện thoại).
  bool _chromeVisible = true;

  /// Giữ màn sáng + ẩn thanh hệ thống; trả lại nguyên trạng khi rời trang.
  final ReaderScreenGuard _screen = ReaderScreenGuard();

  /// Ghi danh các đoạn đang dựng — để biết đoạn nào ở đầu màn (dấu trang).
  final ReaderParagraphTracker _tracker = ReaderParagraphTracker();

  late final ReaderBookmarkController _bookmarks;

  late final ReaderAutoScroller _auto = ReaderAutoScroller(
    controller: _scroll,
    speed: () => _settings.autoScrollSpeed,
    onReachEnd: () {
      final next = _nextId;
      if (next == null) return false;
      _goTo(next);
      return true;
    },
  );

  /// Dải tai thỏ / status bar lớn nhất từng thấy. Ẩn thanh hệ thống làm
  /// `viewPadding.top` co lại; bám theo nó thì cả cột chữ giật lên giật xuống
  /// mỗi lần chạm ẩn/hiện, nên chỉ cho dải này lớn dần.
  double _statusInset = 0;

  /// Dải trên cùng cột chữ chừa cho thanh tiêu đề nổi.
  double get _topInset => _statusInset + kToolbarHeight + 8;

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
    _bookmarks = ReaderBookmarkController(
      store: widget.prefs.bookmarks,
      progress: widget.prefs.progress,
      source: widget.api.source,
      bookId: widget.book.id,
      keeper: _keeper,
      tracker: _tracker,
    );
    _screen.keepAwake(_settings.keepScreenOn);
    widget.prefs.contentRules.revision.addListener(_onRulesChanged);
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
    widget.prefs.contentRules.revision.removeListener(_onRulesChanged);
    _auto.dispose();
    _screen.dispose();
    _lifecycle.dispose();
    _liveSettings.dispose();
    _keeper.dispose();
    _keyboardFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggleChrome() => _setChrome(!_chromeVisible);

  void _setChrome(bool visible) {
    setState(() => _chromeVisible = visible);
    _screen.immersive(!visible);
  }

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
      _show(content);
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
    if (!mounted) return;
    if (content == null) {
      // Tự cuộn đang chờ chương này mà nạp hỏng -> tắt hẳn, đừng treo viên
      // điều khiển "đang chạy" trên một trang báo lỗi.
      _auto.stop();
      return;
    }
    // Cố ý không `await`: restore tự chờ một khung hình cho ListView gắn xong.
    unawaited(_keeper.restore(_chapterId));
    _auto.chapterChanged();
  }

  /// Gắn nội dung chương (đã qua bộ lọc chữ rác) vào trang.
  void _show(ChapterContent raw) {
    setState(() {
      _raw = raw;
      _content = _filtered(raw);
      _loading = false;
      _error = null;
    });
  }

  ChapterContent _filtered(ChapterContent raw) =>
      _filter.isEmpty ? raw : raw.withParagraphs(_filter.apply(raw.paragraphs));

  /// Quy tắc lọc vừa đổi (trang "Lọc nội dung") -> lọc lại chương đang mở.
  void _onRulesChanged() {
    _filter = widget.prefs.contentRules.filter;
    final raw = _raw;
    if (raw != null && mounted) _show(raw);
  }

  /// Rung nhẹ (nơi thiết bị hỗ trợ) khi lật trang — phản hồi vật lý cho thao
  /// tác nối tiếp "Sau/Trước", đọc cảm giác nối mạch hơn. Bỏ qua lặng lẽ trên
  /// máy không có haptic. Chạy bất đồng bộ, không chặn việc lật trang.
  static void _pageTurnFeedback() {
    HapticFeedback.lightImpact();
  }

  void _goTo(String? id) {
    if (id == null) return;
    _pageTurnFeedback(); // lật trang có xác nhận vật lý
    _keeper.flush(); // chốt tiến độ chương hiện tại trước khi rời đi
    // Chương đã có trong bộ nhớ đệm phiên (đọc rồi hoặc prefetch xong) thì hiện
    // ngay, không nháy khung xương: gắn nội dung luôn, rồi restore chỗ đọc sau.
    final cached = _contentService.get(id);
    setState(() => _chapterId = id);
    if (cached != null) {
      _show(cached);
      // Ghi nhận đang đọc để nút "Đang đọc" vẫn đúng khi chuyển nhanh qua các
      // chương đã cache.
      widget.api
          .recordReading(widget.book, id, cached.index)
          .catchError((_) {});
      unawaited(_keeper.restore(id));
      _auto.chapterChanged();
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
  void _settingsCommitted() => _commitSettings(_liveSettings.value);

  /// Chốt + lưu settings. [relayout] = bố cục chữ có thể đã đổi -> khôi phục
  /// chỗ đọc theo bố cục mới; đổi tốc độ tự cuộn thì không (khôi phục giữa lúc
  /// đang cuộn là giật lùi).
  ///
  /// Cố ý **không** `flush` trước: lúc kéo slider chữ đã dàn lại theo cỡ mới mà
  /// chữ ký bố cục vẫn là bản cũ — ghi lúc đó là ghi offset sai đè chỗ đọc dở.
  void _commitSettings(ReaderSettings next, {bool relayout = true}) {
    setState(() => _settings = next);
    _liveSettings.value = next;
    _screen.keepAwake(next.keepScreenOn);
    unawaited(widget.prefs.saveReaderSettings(next));
    if (relayout) unawaited(_keeper.restore(_chapterId));
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    // Chỉ cho lớn dần — xem [_statusInset].
    _statusInset = math.max(
      _statusInset,
      MediaQuery.viewPaddingOf(context).top,
    );
    // Chỗ đọc dở tính theo pixel nên chỉ đúng với đúng bố cục đang hiển thị.
    _keeper.useLayout(
      _settings.layoutSignature(readerTextWidth(context, _settings)),
    );
    return ReaderView(
      book: widget.book,
      theme: _t,
      content: content,
      chromeVisible: _chromeVisible,
      progressRatio: _keeper.ratio,
      liveSettings: _liveSettings,
      scrollController: _scroll,
      tracker: _tracker,
      autoScroller: _auto,
      loading: _loading,
      error: _error,
      prevId: _prevId,
      nextId: _nextId,
      keyboardFocus: _keyboardFocus,
      topInset: _topInset,
      nav: _nav,
      currentChapterId: _chapterId,
      navHasFuture: _navFuture != null,
      loadNav: _loadNav,
      currentSettings: () => _settings,
      onLiveSettingsChange: _liveSettingsChanged,
      onSettingsCommitted: _settingsCommitted,
      actions: _menuActions,
      onTapUp: _handleTapUp,
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onKey: _keys.handle,
      onGoTo: _goTo,
      onRetry: _load,
      onParagraphLongPress: _onParagraphLongPress,
      onAutoScrollSpeed: (v) => _commitSettings(
        _settings.copyWith(autoScrollSpeed: v),
        relayout: false,
      ),
    );
  }
}
