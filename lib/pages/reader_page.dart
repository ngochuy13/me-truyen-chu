import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chapter.dart';
import '../models/chapter_content.dart';
import '../models/story.dart';
import '../services/epub/epub_builder.dart';
import '../services/epub/epub_download_service.dart';
import '../services/epub/epub_store.dart';
import '../services/metruyen_api.dart';
import '../services/prefs.dart';
import '../theme/reader/reader_settings.dart';
import '../utils/responsive.dart';
import '../widgets/status_views.dart';
import 'reader/reader_chapter_list_sheet.dart';
import 'reader/reader_scroll_keeper.dart';
import 'reader/reader_settings_sheet.dart';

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
  /// Bề ngang tối đa của cột chữ và padding ngang của nó. Để ở đây vì chữ ký bố
  /// cục phải tính từ đúng hai số này — lệch là mất chỗ đọc dở.
  static const double _columnWidth = 760;
  static const double _columnPadding = 22;

  final ScrollController _scroll = ScrollController();

  late String _chapterId = widget.chapterId;
  ChapterContent? _content;

  /// Bộ nhớ đệm nội dung chương trong phiên đọc: đã đọc rồi hoặc đã prefetch thì
  /// bấm "Sau/Trước" hiện ra ngay, khỏi gọi mạng lại. Giới hạn số chương để
  /// đọc nối tiếp không phình vô hạn (mỗi chương có thể vài trăm KB).
  final Map<String, ChapterContent> _contentCache = {};
  static const _maxCached = 12;

  void _cacheChapter(String id, ChapterContent content) {
    _contentCache[id] = content;
    // Map giữ thứ tự chèn -> bỏ cái cũ nhất khi đầy (LRU đơn giản).
    if (_contentCache.length > _maxCached) {
      _contentCache.remove(_contentCache.keys.first);
    }
  }
  // Seed từ danh sách đã tải sẵn; select-list (nếu có) sẽ thay bằng bản đầy đủ.
  late List<ChapterNavItem> _nav = widget.chapters
      .map(ChapterNavItem.fromChapter)
      .toList();
  bool _loading = true;
  String? _error;
  late ReaderSettings _settings = widget.prefs.readerSettings;

  /// Giữ phím cho cả trang đọc: mũi tên trái/phải lật chương, lên/xuống cuộn.
  /// Đặt ở đây (không phải trong [build]) để node sống suốt vòng đời trang.
  final FocusNode _keyboardFocus = FocusNode(debugLabel: 'reader-keyboard');

  /// Bản epub đã tải (nếu có) — để đọc offline khỏi cần mạng. Nạp một lần.
  LoadedEpub? _offline;
  late final Future<void> _offlineReady = _openOffline();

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

  /// Vị trí + loại thiết bị của tap gần nhất (từ [onTapDown]) — `onTap`
  /// không mang chi tiết, nên giữ tạm để lọc touch và chia vùng trái/giữa/phải.
  Offset? _lastTapPos;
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

  /// Nhãn chương trên thanh tiêu đề: "Chương N · Tên". Nếu tên đã tự mang sẵn
  /// chữ "Chương" thì dùng luôn tên cho khỏi lặp; tên rỗng thì chỉ hiện số.
  String _chapterLabel(ChapterContent content) {
    final name = content.name.trim();
    if (name.isEmpty) return 'Chương ${content.index}';
    if (name.toLowerCase().startsWith('chương')) return name;
    return 'Chương ${content.index} · $name';
  }

  @override
  void initState() {
    super.initState();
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
      (_) => EpubDownloadService.instance.onRead(widget.api.source.id, widget.book),
    );
    _loadNav();
    _load();
    // Làm nóng pipeline offline sớm: bắt đầu mở/giải nén epub (nếu có) ngay từ
    // frame đầu, song song với nav + khung hình — thay vì chỉ chạy khi
    // `_fetchContent` gặp `await _offlineReady` rồi mới chờ nó trước lời gọi
    // mạng (cứu độ trễ chương đầu cho người đã tải epub).
    _offlineReady;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _keeper.dispose();
    _keyboardFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Chia vùng chạm: 35% mép trái = chương trước, 35% mép phải = chương sau,
  /// dải giữa = ẩn/hiện thanh điều hướng dưới (nút Trước/Mục lục/Sau).
  ///
  /// Chỉ nhận tap **chạm** (pointer đơn, không kéo): bàn phím/mouse không
  /// có tap nên desktop giữ nguyên giao diện, và chạm nhầm vào chữ khi đang
  /// cuộn (finger lift sau drag) không kích hoạt nhầm vùng.
  void _handleTapDown(TapDownDetails details) {
    _lastTapPos = details.globalPosition;
    _lastTapKind = details.kind;
  }

  void _handleTap() {
    // Chỉ nhận tap bằng **chạm**: bàn phím/mouse không có tap nên desktop giữ
    // nguyên giao diện. `kind` lấy từ tap-down (onTap không còn chi tiết).
    if (_lastTapKind != PointerDeviceKind.touch) return;
    final pos = _lastTapPos;
    if (pos == null) return;
    final width = MediaQuery.sizeOf(context).width;
    final x = pos.dx;
    if (x < width * 0.35) {
      _goTo(_prevId);
    } else if (x > width * 0.65) {
      _goTo(_nextId);
    } else {
      _toggleChrome();
    }
  }

  /// Bật/tắt thanh UI (tap giữa màn). Giữ nguyên trạng thái sau lần tap —
  /// giống các app đọc truyện phổ biến (Webtoon, Tapas): tap lại để gọi về.
  void _toggleChrome() => setState(() => _chromeVisible = !_chromeVisible);

  /// Thanh UI ẩn khi người dùng tap giữa màn. Giữ [child] trong AnimatedSize
  /// để chiều cao co giãn nhẹ, không giật layout.
  Widget _chrome(Widget child) => AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _chromeVisible ? child : const SizedBox.shrink(),
      );

  /// Bề ngang thật của cột chữ. Chữ ký bố cục phải tính theo đây chứ không phải
  /// bề ngang màn hình: cột chữ đã bị chặn ở [_columnWidth], nên trên desktop
  /// kéo cửa sổ 1400 -> 1000 chữ vẫn ngắt dòng y hệt — ký theo màn hình là vứt
  /// oan offset chính xác rồi tụt về nhắm áng chừng theo tỉ lệ.
  double _textWidth(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final column = screen < _columnWidth ? screen : _columnWidth;
    return column - _columnPadding * 2;
  }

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

  /// Đọc offline-first: chương đã có trong epub thì lấy thẳng từ file (nhanh +
  /// không tốn mạng), chưa có mới gọi API. Bộ nhớ đệm phiên được ưu tiên trên
  /// hết — chương đã đọc / đã prefetch thì hiện ngay, khỏi chờ mạng.
  Future<ChapterContent> _fetchContent(String id) async {
    final cached = _contentCache[id];
    if (cached != null) return cached;
    await _offlineReady;
    final offline = await _offlineChapter(id);
    if (offline != null) {
      // Giữ vào bộ nhớ đệm phiên để mở lại / lật "Sau/Trước" khỏi parse đúp.
      _cacheChapter(id, offline);
      return offline;
    }
    final content = await widget.api.fetchChapterContent(id);
    _cacheChapter(id, content);
    return content;
  }

  /// Tải trước chương liền kề (kế tiếp trước tiên) cho chắc đọc nối tiếp không
  /// phải chờ. Chỉ prefetch chương chưa có trong bộ nhớ đệm phiên; bỏ qua khi
  /// đang đọc offline (nội dung đã có sẵn trong file rồi). Lỗi mạng bị nuốt.
  ///
  /// Hai chương (kế + trước) chạy **song song** — không nối đuôi để chương trước
  /// không phải chờ chương kế (thường xuyên lật về đọc lại đoạn đã qua).
  Future<void> _prefetchNeighbors() async {
    if (_offline != null) return;
    final next = _nextId;
    final prev = _prevId;
    // Chỉ prefetch những chương chưa có trong bộ nhớ đệm phiên.
    final targets = <String>[
      if (next != null && !_contentCache.containsKey(next)) next,
      if (prev != null && !_contentCache.containsKey(prev)) prev,
    ];
    if (targets.isEmpty) return;
    await Future.wait(targets.map((id) async {
      try {
        final content = await widget.api.fetchChapterContent(id);
        if (mounted) _cacheChapter(id, content);
      } catch (_) {
        // Prefetch không bắt buộc — lỗi thì thôi, "Sau" vẫn hoạt động bình thường.
      }
    }));
  }

  /// Nạp epub đã tải (nếu có) trong isolate để không giật khung hình. Manifest
  /// trong epub cũng là danh sách chương đầy đủ -> seed điều hướng khi offline.
  Future<void> _openOffline() async {
    try {
      final path = widget.prefs.epubSettings.path;
      final file = const EpubStore().epubFile(
        Directory(path),
        widget.book.name,
        widget.book.id,
      );
      if (!await file.exists()) return;
      final loaded = await Isolate.run(() => const EpubStore().load(file));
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
    } catch (_) {
      // Không đọc được epub cũng chẳng sao — vẫn tải mạng như thường.
    }
  }

  /// Dựng lại [ChapterContent] từ epub cho chương [id], `null` nếu chưa tải.
  ///
  /// Giải mã xhtml chương (regex quét toàn bộ html) là CPU nặng theo từng chương
  /// — chạy trong isolate để không giật khung hình khi mở chương offline.
  Future<ChapterContent?> _offlineChapter(String id) async {
    final loaded = _offline;
    if (loaded == null) return null;
    for (final c in loaded.manifest.chapters) {
      if (c.id != id || !c.downloaded) continue;
      final xhtml = loaded.chapters[c.index];
      if (xhtml == null) return null;
      final paragraphs = await Isolate.run(
        () => EpubBuilder.parseParagraphs(xhtml),
      );
      return ChapterContent(
        id: id,
        bookId: loaded.manifest.bookId,
        name: c.name,
        index: c.index,
        paragraphs: paragraphs,
        isLocked: c.locked,
      );
    }
    return null;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final content = await _fetchContent(_chapterId);
      if (!mounted) return;
      setState(() => _content = content);
      // Nhớ chương vừa đọc trong phiên (kể cả bản offline) để bấm "Sau/Trước"
      // lần tới hiện ngay.
      _cacheChapter(_chapterId, content);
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
      unawaited(_prefetchNeighbors());
      // Cố ý không `await`: khung hình chỉ dựng được sau khi `_load` nhả
      // luồng và `_loading` về false — chờ ở đây là kẹt cứng ở vòng quay.
      unawaited(_keeper.restore(_chapterId));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Lỗi tải chương: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    final cached = _contentCache[id];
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
      unawaited(_prefetchNeighbors());
      return;
    }
    _load();
  }

  Future<void> _openChapterList() async {
    // Đợi select-list đang tải (nếu có) để mục lục mở ra là có sẵn tên chương,
    // không lấy bản chỉ-số rồi mới nháy tên. Nếu chưa có lần tải nào thì chạy
    // ngay một lần ở đây cho nút không bị "chết".
    if (_nav.isEmpty || _navFuture != null) {
      try {
        await (_navFuture ?? _loadNav());
      } on ApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
    }
    if (_nav.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Truyện này chưa có danh sách chương')),
      );
      return;
    }
    if (!mounted) return; // sau await ở trên, cùng gap async
    final id = await showReaderChapterList(
      context,
      nav: _nav,
      currentId: _chapterId,
      theme: _t,
    );
    if (id != null && id != _chapterId) _goTo(id);
  }

  void _openSettings() => showReaderSettings(
    context,
    settings: _settings,
    // Kéo slider: chỉ setState để thấy ngay cỡ chữ/giãn dòng mới — không ghi
    // đĩa mỗi nấc (saveReaderSettings là I/O) để tránh giật khi lướt nhanh.
    onChanged: (next) => setState(() => _settings = next),
    // Nhả tay: lưu một lần + khôi phục vị trí đọc cho bố cục mới. Thiếu bước
    // này thì đổi cỡ chữ giữa chương nhảy sang paragraph khác (giữ offset pixel
    // cũ trong khi layout đã đổi).
    onCommitted: () {
      widget.prefs.saveReaderSettings(_settings);
      unawaited(_keeper.restore(_chapterId));
    },
  );

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final onBg = _t.text;
    // Chỗ đọc dở tính theo pixel nên chỉ đúng với đúng bố cục đang hiển thị.
    _keeper.useLayout(_settings.layoutSignature(_textWidth(context)));
    return Scaffold(
      backgroundColor: _t.bg,
      // AppBar giữ hiển thị luôn (mỏng, có % tiến độ). Vùng tap giữa màn chỉ
      // ẩn/hiện nav bar dưới — không đụng layout [PreferredSizeWidget] của
      // Scaffold.appBar, an toàn cho cả desktop lẫn mobile.
      appBar: AppBar(
        backgroundColor: _t.bg,
        foregroundColor: onBg,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.book.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: onBg),
            ),
            if (content != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _chapterLabel(content),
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
                    valueListenable: _keeper.ratio,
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
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cài đặt hiển thị',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      // Bọc thân trang bằng Focus để đọc bằng bàn phím: trái/phải lật chương,
      // lên/xuống cuộn. autofocus để vào trang là bấm được ngay, khỏi click.
      // Ngoài ra chia vùng chạm trái/giữa/phải cho mobile: lật chương + ẩn UI.
      body: GestureDetector(
        onTapDown: _handleTapDown,
        onTap: _handleTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: Focus(
                focusNode: _keyboardFocus,
                autofocus: true,
                onKeyEvent: _handleKey,
                child: _buildBody(content),
              ),
            ),
            // Thanh tiến độ mảnh dưới topbar — trực quan hơn số % cô đơn.
            if (content != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _progressLine(onBg),
              ),
          ],
        ),
      ),
      // Nav bar dưới cũng ẩn/hiện theo vùng chạm — đọc liền mạch hơn.
      bottomNavigationBar: content == null
          ? null
          : _chrome(_navBar()),
    );
  }

  /// Một nhịp cuộn của mũi tên lên/xuống — nửa khung nhìn: đủ dài để đọc nhanh
  /// mà vẫn chừa nửa màn cũ làm mốc mắt, giữ nhịp khi bấm liên tục.
  static const _arrowScrollFactor = 0.5;

  /// Nhịp cuộn của Page Up/Page Down — gần trọn một màn.
  static const _pageScrollFactor = 0.9;

  /// Trái/phải lật chương, lên/xuống + PageUp/PageDown cuộn nội dung.
  ///
  /// Lật chương chỉ nhận [KeyDownEvent] (giữ phím không được bắn hàng loạt
  /// chương), còn cuộn thì nhận cả [KeyRepeatEvent] để giữ phím là cuộn đều.
  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final repeat = event is KeyRepeatEvent;
    if (event is! KeyDownEvent && !repeat) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowLeft) {
      if (!repeat) _goTo(_prevId);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (!repeat) _goTo(_nextId);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      return _scrollByViewport(-_arrowScrollFactor);
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      return _scrollByViewport(_arrowScrollFactor);
    }
    if (key == LogicalKeyboardKey.pageUp) {
      return _scrollByViewport(-_pageScrollFactor);
    }
    if (key == LogicalKeyboardKey.pageDown) {
      return _scrollByViewport(_pageScrollFactor);
    }
    return KeyEventResult.ignored;
  }

  /// Cuộn [factor] lần chiều cao khung nhìn (âm = lên). Kẹp trong biên cuộn nên
  /// bấm tiếp ở đầu/cuối chương là vô hại.
  KeyEventResult _scrollByViewport(double factor) {
    if (!_scroll.hasClients) return KeyEventResult.ignored;
    final pos = _scroll.position;
    final target = (pos.pixels + pos.viewportDimension * factor).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    // Đã ở sát biên -> không animate (khỏi nuốt phím một cách vô nghĩa), nhưng
    // vẫn báo handled để mũi tên không rơi xuống ScrollAction mặc định.
    if (target != pos.pixels) {
      pos.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    }
    return KeyEventResult.handled;
  }

  /// Thanh tiến độ 2px theo vị trí đọc trong chương ([_keeper.ratio] —
  /// nguồn số % trên thanh tiêu đề, nên không rebuild cả trang).
  Widget _progressLine(Color onBg) {
    return ValueListenableBuilder<double>(
      valueListenable: _keeper.ratio,
      builder: (context, p, _) => IgnorePointer(
        child: SizedBox(
          width: double.infinity,
          height: 2,
          child: FractionallySizedBox(
            widthFactor: p,
            child: ColoredBox(color: onBg.withValues(alpha: 0.35)),
          ),
        ),
      ),
    );
  }

  /// "Điểm dừng cuối chương": dòng khép + nút chương sau ngay trong nội
  /// dung — đọc tới đáy là thấy lối ra, khỏi phải với xuống nav bar.
  Widget _chapterEndCap(ChapterContent content) {
    final nextId = _nextId;
    return Column(
      children: [
        const SizedBox(height: 12),
        Center(
          child: Text(
            nextId == null ? '— Hết truyện —' : '— Hết chương ${content.index} —',
            style: TextStyle(
              fontSize: 14,
              color: _t.text.withValues(alpha: 0.5),
            ),
          ),
        ),
        if (nextId != null)
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 28),
            child: FilledButton.icon(
              onPressed: () => _goTo(nextId),
              icon: const Icon(Icons.chevron_right),
              label: const Text('Chương sau'),
            ),
          ),
      ],
    );
  }

  Widget _buildBody(ChapterContent? content) {
    if (_loading) {
      // Khung xương tông theo nền trình đọc (không theo theme app).
      return _ReaderSkeleton(onBg: _t.text.withValues(alpha: 0.18));
    }
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (content == null || content.isEmpty) {
      return EmptyView(
        icon: content?.isLocked == true
            ? Icons.lock_outline
            : Icons.article_outlined,
        message: content?.isLocked == true
            ? 'Chương này cần mở khoá (VIP).'
            : 'Chương chưa có nội dung.',
      );
    }
    // TextStyle title/đoạn văn đắt (mỗi cái gọi font.apply) — hoist lên để tính
    // một lần mỗi rebuild thay vì trong itemBuilder (chương dài = hàng trăm lần
    // dựng lại TextStyle thừa cho từng paragraph).
    final titleStyle = _settings.titleStyle;
    final paragraphStyle = _settings.paragraphStyle;
    return Scrollbar(
      controller: _scroll,
      child: ContentWidth(
        maxWidth: _columnWidth,
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(
            _columnPadding,
            12,
            _columnPadding,
            40,
          ),
          // +2 = dòng tiêu đề (i=0) + các đoạn (i=1..N) + cap cuối chương
          // (i=N+1). Nhầm index cap sang N là rơi ra paragraphs[N] (vượt range).
          itemCount: content.paragraphs.length + 2,
          itemBuilder: (context, i) {
            if (i == content.paragraphs.length + 1) return _chapterEndCap(content);
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  content.name.isEmpty
                      ? 'Chương ${content.index}'
                      : content.name,
                  style: titleStyle,
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                content.paragraphs[i - 1],
                style: paragraphStyle,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _navBar() {
    final prevId = _prevId;
    final nextId = _nextId;
    return Container(
      color: _t.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: _t.text),
                  onPressed: prevId == null ? null : () => _goTo(prevId),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Trước'),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 52,
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _t.text,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: _openChapterList,
                  child: const Icon(Icons.format_list_bulleted),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: nextId == null ? null : () => _goTo(nextId),
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Sau'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Khung xương cho nội dung chương lúc đang tải — vài dòng văn giả theo độ rộng
/// khác nhau, tông theo nền trình đọc ([onBg] = màu chữ bị làm trong suốt) để
/// không lệch với nền văn bản sáng/tối của người dùng.
class _ReaderSkeleton extends StatelessWidget {
  final Color onBg;
  const _ReaderSkeleton({required this.onBg});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 40),
      children: [
        _ReaderPara(opacity: onBg, width: 180, height: 22),
        const SizedBox(height: 28),
        for (final w in const [
          290.0, 380.0, 340.0, 300.0, 370.0, 320.0, 350.0, 280.0,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _ReaderPara(opacity: onBg, width: w, height: 14),
          ),
      ],
    );
  }
}

/// Một dòng văn giả cho [_ReaderSkeleton], tự nhấp nháy bằng opacity.
class _ReaderPara extends StatefulWidget {
  final Color opacity;
  final double width;
  final double height;

  const _ReaderPara({
    required this.opacity,
    required this.width,
    required this.height,
  });

  @override
  State<_ReaderPara> createState() => _ReaderParaState();
}

class _ReaderParaState extends State<_ReaderPara>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.35,
    upperBound: 0.75,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) =>
          Opacity(opacity: _ctrl.value, child: child),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.opacity,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}
