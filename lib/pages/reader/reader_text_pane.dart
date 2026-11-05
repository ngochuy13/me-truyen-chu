import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../models/chapter_content.dart';
import '../../theme/reader/reader_settings.dart';
import '../../utils/responsive.dart';
import 'reader_end_cap.dart';
import 'reader_paragraph_tracker.dart';

/// Bề ngang tối đa của cột chữ. Chữ ký bố cục phải tính theo đây chứ không
/// phải bề ngang màn hình: cột chữ đã bị chặn ở đây, nên trên desktop kéo cửa
/// sổ 1400 -> 1000 chữ vẫn ngắt dòng y hệt — ký theo màn hình là vứt oan
/// offset chính xác rồi tụt về nhắm áng chừng theo tỉ lệ.
const double readerColumnWidth = 760;

/// Bề ngang thật dành cho chữ (cột chữ trừ lề hai bên).
double readerTextWidth(BuildContext context, ReaderSettings settings) {
  final screen = MediaQuery.sizeOf(context).width;
  final column = screen < readerColumnWidth ? screen : readerColumnWidth;
  return column - settings.horizontalPadding * 2;
}

/// Cột chữ của chương đang đọc: thanh cuộn + danh sách paragraph + nút
/// "Chương sau" ở cuối.
///
/// Nhận [liveSettings] là một `ValueListenable` của *settings đang preview*
/// (cỡ chữ/giãn dòng), nên khi kéo slider cỡ chữ thì chỉ pane này relayout —
/// reader (appbar, chrome, vùng tap) không dựng lại theo từng nấc. Đó là điểm
/// chống giật khi chương dài: `ListView.builder` vốn đã lazy (chỉ dựng các
/// paragraph đang thấy), nhưng toàn bộ cột chữ cần relayout khi cỡ chữ thay
/// đổi — cô lập vào đây cho phạm vi rebuild nhỏ nhất.
class ReaderTextPane extends StatelessWidget {
  final ChapterContent content;
  final ValueListenable<ReaderSettings> liveSettings;
  final ScrollController scrollController;
  final ReaderParagraphTracker tracker;

  /// Chừa chỗ trên/dưới cho thanh công cụ nổi — chữ đầu/cuối chương không bị
  /// che khi thanh đang hiện.
  final double topInset;
  final double bottomInset;

  /// Khác `null` khi có chương kế tiếp — hiện nút "Chương sau" ở cuối chương.
  final VoidCallback? onOpenNext;

  /// Nhấn giữ một đoạn văn (chỉ số trong [ChapterContent.paragraphs]).
  final ValueChanged<int>? onParagraphLongPress;

  const ReaderTextPane({
    super.key,
    required this.content,
    required this.liveSettings,
    required this.scrollController,
    required this.tracker,
    this.topInset = 12,
    this.bottomInset = 40,
    this.onOpenNext,
    this.onParagraphLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ReaderSettings>(
      valueListenable: liveSettings,
      builder: (context, settings, _) {
        // TextStyle title/đoạn văn đắt (mỗi cái gọi font.apply) — hoist lên để
        // tính một lần mỗi rebuild thay vì trong itemBuilder (chương dài = hàng
        // trăm lần dựng lại TextStyle thừa cho từng paragraph).
        final titleStyle = settings.titleStyle;
        final paragraphStyle = settings.paragraphStyle;
        final align = settings.paragraphAlign;
        final paragraphs = content.paragraphs;
        return Scrollbar(
          controller: scrollController,
          child: ContentWidth(
            maxWidth: readerColumnWidth,
            child: ListView.builder(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                settings.horizontalPadding,
                topInset,
                settings.horizontalPadding,
                bottomInset,
              ),
              // +2 = dòng tiêu đề (i=0) + các đoạn (i=1..N) + cap cuối chương
              // (i=N+1). Nhầm index cap sang N là rơi ra paragraphs[N] (vượt range).
              itemCount: paragraphs.length + 2,
              itemBuilder: (context, i) {
                if (i == paragraphs.length + 1) {
                  return ReaderEndCap(
                    onOpenNext: onOpenNext,
                    textColor: settings.theme.text,
                    chapterNumber: content.index,
                  );
                }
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
                final index = i - 1;
                return TrackedParagraph(
                  tracker: tracker,
                  index: index,
                  child: GestureDetector(
                    onLongPress: onParagraphLongPress == null
                        ? null
                        : () => onParagraphLongPress!(index),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: settings.paragraphGap),
                      child: Text(
                        paragraphs[index],
                        style: paragraphStyle,
                        textAlign: align,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
