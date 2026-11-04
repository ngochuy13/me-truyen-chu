import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/chapter.dart';
import '../../models/chapter_content.dart';
import '../../models/story.dart';
import '../../services/metruyen_api.dart';
import '../../theme/reader/reader_settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/status_views.dart';
import 'reader_chapter_list_sheet.dart';
import 'reader_settings_sheet.dart';
import 'reader_skeleton.dart';
import 'reader_text_pane.dart';

/// Toàn bộ phần trình bày của trình đọc + các hành động mở sheet (mục lục,
/// cài đặt hiển thị) — dữ liệu + callback do [_ReaderPageState] cung cấp, giữ
/// cho state logic gọn và tách khỏi widget.
class ReaderView extends StatelessWidget {
  final Story book;
  final ReaderTheme theme;
  final ChapterContent? content;
  final bool chromeVisible;
  final ValueListenable<double> progressRatio;
  final ValueNotifier<ReaderSettings> liveSettings;
  final ScrollController scrollController;
  final bool loading;
  final String? error;
  final String? prevId;
  final String? nextId;
  final FocusNode keyboardFocus;

  // Cho hành động "Mục lục".
  final List<ChapterNavItem> nav;
  final String currentChapterId;
  final bool navHasFuture;
  final Future<void> Function() loadNav;

  // Cho hành động "Cài đặt hiển thị".
  final ReaderSettings Function() currentSettings;
  final void Function(ReaderSettings next) onLiveSettingsChange;
  final VoidCallback onSettingsCommitted;

  final GestureTapDownCallback onTapDown;
  final GestureTapCallback onTap;
  final FocusOnKeyEventCallback onKey;
  final void Function(String?) onGoTo;
  final VoidCallback onRetry;

  /// Bấm "Tải chương về" — do [_ReaderPageState] cung cấp (mở sheet chọn số).
  final VoidCallback? onDownload;

  const ReaderView({
    super.key,
    required this.book,
    required this.theme,
    required this.content,
    required this.chromeVisible,
    required this.progressRatio,
    required this.liveSettings,
    required this.scrollController,
    required this.loading,
    required this.error,
    required this.prevId,
    required this.nextId,
    required this.keyboardFocus,
    required this.nav,
    required this.currentChapterId,
    required this.navHasFuture,
    required this.loadNav,
    required this.currentSettings,
    required this.onLiveSettingsChange,
    required this.onSettingsCommitted,
    required this.onTapDown,
    required this.onTap,
    required this.onKey,
    required this.onGoTo,
    required this.onRetry,
    this.onDownload,
  });

  /// Nhãn chương trên thanh tiêu đề: "Chương N · Tên". Nếu tên đã tự mang sẵn
  /// chữ "Chương" thì dùng luôn tên cho khỏi lặp; tên rỗng thì chỉ hiện số.
  String _chapterLabel(ChapterContent c) {
    final name = c.name.trim();
    if (name.isEmpty) return 'Chương ${c.index}';
    if (name.toLowerCase().startsWith('chương')) return name;
    return 'Chương ${c.index} · $name';
  }

  Widget _chrome(Widget child) => AnimatedSize(
    duration: AppMotion.sheet,
    curve: AppMotion.enter,
    alignment: Alignment.topCenter,
    child: chromeVisible ? child : const SizedBox.shrink(),
  );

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

  /// Mở sheet cài đặt hiển thị. Kéo slider cỡ chữ/giãn dòng: chỉ cập nhật
  /// [liveSettings] để pane text relayout theo, KHÔNG setState cả trang mỗi
  /// nấc — không ghi đĩa mỗi nấc (saveReaderSettings là I/O) để tránh giật khi
  /// lướt nhanh. Đổi nền/font thì "chrome" (màu scaffold/appbar/nav) cũng phải
  /// dựng lại — còn riêng cỡ chữ/giãn dòng thì pane text là đủ.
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
      // Nhả tay: chốt settings đang preview làm giá trị cam kết, lưu một lần +
      // khôi phục vị trí đọc cho bố cục mới. Thiếu bước này thì đổi cỡ chữ giữa
      // chương nhảy sang paragraph khác (giữ offset pixel cũ trong khi layout
      // đã đổi).
      onCommitted: onSettingsCommitted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final onBg = theme.text;
    return Scaffold(
      backgroundColor: theme.bg,
      // AppBar giữ hiển thị luôn (mỏng, có % tiến độ). Vùng tap giữa màn chỉ
      // ẩn/hiện nav bar dưới — không đụng layout [PreferredSizeWidget] của
      // Scaffold.appBar, an toàn cho cả desktop lẫn mobile.
      appBar: AppBar(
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
            if (content != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _chapterLabel(content!),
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
              ),
          ],
        ),
        actions: [
          if (onDownload != null)
            IconButton(
              tooltip: 'Tải chương về',
              onPressed: onDownload,
              icon: const Icon(Icons.download_outlined),
            ),
          IconButton(
            tooltip: 'Cài đặt hiển thị',
            onPressed: () => openSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      // Bọc thân trang bằng Focus để đọc bằng bàn phím: trái/phải lật chương,
      // lên/xuống cuộn. autofocus để vào trang là bấm được ngay, khỏi click.
      // Ngoài ra chia vùng chạm trái/giữa/phải cho mobile: lật chương + ẩn UI.
      body: GestureDetector(
        onTapDown: onTapDown,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: Focus(
                focusNode: keyboardFocus,
                autofocus: true,
                onKeyEvent: onKey,
                child: _buildBody(),
              ),
            ),
            // Thanh tiến độ mảnh dưới topbar — trực quan hơn số % cô đơn.
            if (content != null)
              Positioned(top: 0, left: 0, right: 0, child: _progressLine(onBg)),
          ],
        ),
      ),
      // Nav bar dưới cũng ẩn/hiện theo vùng chạm — đọc liền mạch hơn.
      bottomNavigationBar: content == null ? null : _chrome(_navBar(context)),
    );
  }

  /// Thanh tiến độ 2px theo vị trí đọc trong chương ([progressRatio] —
  /// nguồn số % trên thanh tiêu đề, nên không rebuild cả trang).
  Widget _progressLine(Color onBg) {
    return ValueListenableBuilder<double>(
      valueListenable: progressRatio,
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

  Widget _buildBody() {
    if (loading) {
      // Khung xương tông theo nền trình đọc (không theo theme app).
      return ReaderSkeleton(onBg: theme.text.withValues(alpha: 0.18));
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
      onOpenNext: nextId == null ? null : () => onGoTo(nextId),
    );
  }

  Widget _navBar(BuildContext context) {
    final prevId = this.prevId;
    final nextId = this.nextId;
    return Container(
      color: theme.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: theme.text),
                  onPressed: prevId == null ? null : () => onGoTo(prevId),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Trước'),
                ),
              ),
              const SizedBox(width: 12),
              // Nút chỉ có icon — cần tooltip để screen reader đọc được tên
              // (tooltip đồng thời là nhãn semantic của nút).
              SizedBox(
                width: 52,
                height: 44,
                child: Tooltip(
                  message: 'Mục lục',
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.text,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => openChapterList(context),
                    child: const Icon(Icons.format_list_bulleted),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: nextId == null ? null : () => onGoTo(nextId),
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

/// Bề ngang tối đa của cột chữ và padding ngang của nó. Chữ ký bố cục phải
/// tính theo đây chứ không phải bề ngang màn hình: cột chữ đã bị chặn ở đây,
/// nên trên desktop kéo cửa sổ 1400 -> 1000 chữ vẫn ngắt dòng y hệt — ký theo
/// màn hình là vứt oan offset chính xác rồi tụt về nhắm áng chừng theo tỉ lệ.
const double readerColumnWidth = 760;
const double readerColumnPadding = 22;

double readerTextWidth(BuildContext context) {
  final screen = MediaQuery.sizeOf(context).width;
  final column = screen < readerColumnWidth ? screen : readerColumnWidth;
  return column - readerColumnPadding * 2;
}
