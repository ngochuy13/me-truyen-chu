import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../models/chapter_content.dart';
import '../../theme/reader/reader_settings.dart';
import '../../utils/responsive.dart';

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

  /// Khác `null` khi có chương kế tiếp — hiện nút "Chương sau" ở cuối chương.
  final VoidCallback? onOpenNext;

  const ReaderTextPane({
    super.key,
    required this.content,
    required this.liveSettings,
    required this.scrollController,
    this.onOpenNext,
  });

  /// Bề ngang tối đa của cột chữ và padding ngang của nó — phải khớp với
  /// `_columnWidth`/`_columnPadding` trong `reader_page.dart` (cùng dùng để
  /// tính chữ ký bố cục chỗ-đọc-dở theo pixel).
  static const double _columnWidth = 760;
  static const double _columnPadding = 22;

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
        return Scrollbar(
          controller: scrollController,
          child: ContentWidth(
            maxWidth: _columnWidth,
            child: ListView.builder(
              controller: scrollController,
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
                if (i == content.paragraphs.length + 1) {
                  return _EndCap(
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
                return Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(content.paragraphs[i - 1], style: paragraphStyle),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// "Điểm dừng cuối chương": dòng khép + nút chương sau ngay trong nội dung —
/// đọc tới đáy là thấy lối ra, khỏi phải với xuống nav bar.
class _EndCap extends StatelessWidget {
  final VoidCallback? onOpenNext;
  final Color textColor;
  final int chapterNumber;

  const _EndCap({
    required this.onOpenNext,
    required this.textColor,
    required this.chapterNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Center(
          child: Text(
            onOpenNext == null
                ? '— Hết truyện —'
                : '— Hết chương $chapterNumber —',
            style: TextStyle(
              fontSize: 14,
              color: textColor.withValues(alpha: 0.5),
            ),
          ),
        ),
        if (onOpenNext != null)
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 28),
            child: FilledButton.icon(
              onPressed: onOpenNext,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Chương sau'),
            ),
          ),
      ],
    );
  }
}
