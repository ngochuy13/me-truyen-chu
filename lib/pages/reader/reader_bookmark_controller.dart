import '../../models/chapter_content.dart';
import '../../services/bookmarks.dart';
import '../../services/reading_progress.dart';
import '../../services/source/novel_source.dart';
import 'reader_paragraph_tracker.dart';
import 'reader_scroll_keeper.dart';

/// Đặt và mở dấu trang trong trình đọc — gom phần "chụp chỗ đang đọc" và
/// "chuẩn bị nhảy về" ra khỏi state của trang đọc.
class ReaderBookmarkController {
  ReaderBookmarkController({
    required this.store,
    required this.progress,
    required this.source,
    required this.bookId,
    required this.keeper,
    required this.tracker,
  });

  final BookmarkStore store;
  final ReadingProgressStore progress;
  final NovelSource source;
  final String bookId;
  final ReaderScrollKeeper keeper;
  final ReaderParagraphTracker tracker;

  List<Bookmark> get all => store.of(source, bookId);

  /// Đặt dấu trang ở đoạn [paragraph] (nhấn giữ), hoặc — khi `null` — ở đoạn
  /// đầu tiên đang lộ ra dưới mép trên ([topInset] là dải bị thanh trên che).
  /// Trả về dấu trang vừa lưu, `null` nếu chưa đo được vị trí.
  Future<Bookmark?> add(
    ChapterContent content, {
    int? paragraph,
    double topInset = 0,
  }) async {
    final spot = keeper.currentSpot;
    if (spot == null || content.paragraphs.isEmpty) return null;
    final position = keeper.controller.position;
    final index =
        (paragraph ?? tracker.firstVisible(position, topInset: topInset) ?? 0)
            .clamp(0, content.paragraphs.length - 1);
    final mark = Bookmark(
      createdAt: DateTime.now().millisecondsSinceEpoch,
      chapterId: content.id,
      chapterIndex: content.index,
      chapterName: content.name,
      paragraph: index,
      snippet: Bookmark.snippetOf(content.paragraphs[index]),
      spot: spot,
    );
    await store.add(source, bookId, mark);
    return mark;
  }

  /// Ghi chỗ của [mark] làm "chỗ đọc dở" của chương đó, để lượt khôi phục vị
  /// trí kế tiếp ([ReaderScrollKeeper.restore]) đưa người đọc về đúng chỗ.
  ///
  /// Chốt tiến độ đang treo **trước**, kẻo nhịp ghi trễ của chương hiện tại
  /// đè lên chỗ vừa đặt.
  Future<void> prepareJump(Bookmark mark) async {
    keeper.flush();
    await progress.save(
      source,
      bookId: bookId,
      chapterId: mark.chapterId,
      spot: mark.spot,
    );
  }
}
