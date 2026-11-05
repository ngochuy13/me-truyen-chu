import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../models/chapter_content.dart';
import '../../models/story.dart';
import '../../services/metruyen_api.dart';
import '../../theme/reader/reader_settings.dart';
import '../../widgets/status_views.dart';
import 'reader_auto_scroll_bar.dart';
import 'reader_auto_scroller.dart';
import 'reader_chapter_list_sheet.dart';
import 'reader_nav_bar.dart';
import 'reader_overlays.dart';
import 'reader_paragraph_tracker.dart';
import 'reader_settings_sheet.dart';
import 'reader_skeleton.dart';
import 'reader_text_pane.dart';
import 'reader_top_bar.dart';

export 'reader_top_bar.dart' show ReaderMenuActions;

/// Toàn bộ phần trình bày của trình đọc + các hành động mở sheet (mục lục,
/// cài đặt hiển thị) — dữ liệu + callback do [_ReaderPageState] cung cấp, giữ
/// cho state logic gọn và tách khỏi widget.
///
/// Thanh trên/dưới **nổi đè** lên cột chữ (không chiếm chỗ trong bố cục): ẩn
/// hiện để đọc toàn màn hình mà chữ không xô lệch, chỗ đọc dở không nhảy.
class ReaderView extends StatelessWidget {
  final Story book;
  final ReaderTheme theme;
  final ChapterContent? content;
  final bool chromeVisible;
  final ValueListenable<double> progressRatio;
  final ValueNotifier<ReaderSettings> liveSettings;
  final ScrollController scrollController;
  final ReaderParagraphTracker tracker;
  final ReaderAutoScroller autoScroller;
  final bool loading;
  final String? error;
  final String? prevId;
  final String? nextId;
  final FocusNode keyboardFocus;

  /// Dải trên cùng mà cột chữ chừa cho thanh tiêu đề + tai thỏ.
  final double topInset;

  // Cho hành động "Mục lục".
  final List<ChapterNavItem> nav;
  final String currentChapterId;
  final bool navHasFuture;
  final Future<void> Function() loadNav;

  // Cho hành động "Cài đặt hiển thị".
  final ReaderSettings Function() currentSettings;
  final void Function(ReaderSettings next) onLiveSettingsChange;
  final VoidCallback onSettingsCommitted;

  final ReaderMenuActions actions;
  final GestureTapUpCallback onTapUp;
  final PointerDownEventListener onPointerDown;

  /// Ngón tay nhấc lên **hoặc** cử chỉ bị huỷ — cả hai đều là "thôi giữ".
  final ValueChanged<PointerEvent> onPointerUp;
  final FocusOnKeyEventCallback onKey;
  final void Function(String?) onGoTo;
  final VoidCallback onRetry;
  final ValueChanged<int> onParagraphLongPress;
  final ValueChanged<double> onAutoScrollSpeed;

  const ReaderView({
    super.key,
    required this.book,
    required this.theme,
    required this.content,
    required this.chromeVisible,
    required this.progressRatio,
    required this.liveSettings,
    required this.scrollController,
    required this.tracker,
    required this.autoScroller,
    required this.loading,
    required this.error,
    required this.prevId,
    required this.nextId,
    required this.keyboardFocus,
    required this.topInset,
    required this.nav,
    required this.currentChapterId,
    required this.navHasFuture,
    required this.loadNav,
    required this.currentSettings,
    required this.onLiveSettingsChange,
    required this.onSettingsCommitted,
    required this.actions,
    required this.onTapUp,
    required this.onPointerDown,
    required this.onPointerUp,
    required this.onKey,
    required this.onGoTo,
    required this.onRetry,
    required this.onParagraphLongPress,
    required this.onAutoScrollSpeed,
  });

  /// Chừa đáy cho thanh điều hướng (~60px) + thanh tự cuộn.
  static const double _navBarReserve = 96;

  /// Mở mục lục — đợi select-list đang tải (nếu có) để mục lục mở ra là có sẵn
  /// tên chương, không lấy bản chỉ-số rồi mới nháy tên. Nếu chưa có lần tải nào
  /// thì chạy ngay một lần ở đây cho nút không bị "chết".
  Future<void> openChapterList(BuildContext context) async {
    if (nav.isEmpty || navHasFuture) {
      try {
        await loadNav();
      } on ApiException catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
    }
    if (nav.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Truyện này chưa có danh sách chương')),
      );
      return;
    }
    if (!context.mounted) return; // sau await ở trên, cùng gap async
    final id = await showReaderChapterList(
      context,
      nav: nav,
      currentId: currentChapterId,
      theme: theme,
    );
    if (id != null && id != currentChapterId) onGoTo(id);
  }

  /// Mở sheet cài đặt hiển thị. Kéo slider: chỉ cập nhật [liveSettings] để
  /// pane text (và lớp độ sáng) vẽ theo, KHÔNG setState cả trang mỗi nấc và
  /// không ghi đĩa mỗi nấc. Đổi nền/font thì "chrome" (màu scaffold/appbar/nav)
  /// cũng phải dựng lại — còn lại pane text là đủ.
  void openSettings(BuildContext context) {
    showReaderSettings(
      context,
      settings: currentSettings(),
      onChanged: (next) {
        liveSettings.value = next;
        if (next.themeId != currentSettings().themeId ||
            next.fontId != currentSettings().fontId) {
          onLiveSettingsChange(next);
        }
      },
      // Nhả tay / chọn xong: chốt settings đang preview làm giá trị cam kết,
      // lưu một lần + khôi phục vị trí đọc cho bố cục mới.
      onCommitted: onSettingsCommitted,
      onOpenContentRules: () {
        Navigator.of(context).pop(); // đóng sheet trước khi mở trang lọc
        actions.openContentRules();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset =
        MediaQuery.viewPaddingOf(context).bottom + _navBarReserve;
    return Scaffold(
      backgroundColor: theme.bg,
      body: Listener(
        // Chạm giữ màn hình thì tự cuộn tạm nhường tay người dùng.
        onPointerDown: onPointerDown,
        onPointerUp: onPointerUp,
        onPointerCancel: onPointerUp,
        child: Stack(
          children: [
            // Bọc thân trang bằng Focus để đọc bằng bàn phím: trái/phải lật
            // chương, lên/xuống cuộn. autofocus để vào trang là bấm được ngay.
            Positioned.fill(
              child: GestureDetector(
                onTapUp: onTapUp,
                child: Focus(
                  focusNode: keyboardFocus,
                  autofocus: true,
                  onKeyEvent: onKey,
                  child: _buildBody(bottomInset),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ReaderSlide(
                visible: chromeVisible,
                hiddenOffset: const Offset(0, -1),
                child: ReaderTopBar(
                  book: book,
                  theme: theme,
                  content: content,
                  progressRatio: progressRatio,
                  actions: actions,
                  onOpenSettings: () => openSettings(context),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ReaderAutoScrollBar(
                    scroller: autoScroller,
                    theme: theme,
                    speed: currentSettings().autoScrollSpeed,
                    onSpeedChanged: onAutoScrollSpeed,
                  ),
                  if (content != null)
                    ReaderSlide(
                      visible: chromeVisible,
                      hiddenOffset: const Offset(0, 1),
                      child: ReaderNavBar(
                        theme: theme,
                        onPrev: prevId == null ? null : () => onGoTo(prevId),
                        onNext: nextId == null ? null : () => onGoTo(nextId),
                        onOpenChapterList: () => openChapterList(context),
                      ),
                    ),
                ],
              ),
            ),
            // Thanh tiến độ mảnh ở đáy — vẫn thấy khi đọc toàn màn hình.
            if (content != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ReaderProgressLine(
                  ratio: progressRatio,
                  color: theme.text.withValues(alpha: 0.35),
                ),
              ),
            Positioned.fill(child: ReaderDimLayer(settings: liveSettings)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(double bottomInset) {
    if (loading) {
      // Khung xương tông theo nền trình đọc (không theo theme app).
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: ReaderSkeleton(onBg: theme.text.withValues(alpha: 0.18)),
      );
    }
    if (error != null) {
      return ErrorView(message: error!, onRetry: onRetry);
    }
    final content = this.content;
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
    return ReaderTextPane(
      content: content,
      liveSettings: liveSettings,
      scrollController: scrollController,
      tracker: tracker,
      topInset: topInset,
      bottomInset: bottomInset,
      onOpenNext: nextId == null ? null : () => onGoTo(nextId),
      onParagraphLongPress: onParagraphLongPress,
    );
  }
}
