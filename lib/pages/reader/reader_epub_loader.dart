import 'dart:io';
import 'dart:isolate';

import '../../models/chapter_content.dart';
import '../../models/story.dart';
import '../../services/epub/epub_builder.dart';
import '../../services/epub/epub_store.dart';
import '../../services/prefs.dart';

/// Đọc nội dung chương từ bản epub đã tải (nếu có) — tách khỏi state trình
/// đọc vì là một khối tự chứa: chỉ phụ thuộc [Prefs] + [Story] + epub store.
/// Chạy trong isolate để không giật khung hình.
class ReaderEpubLoader {
  final Prefs prefs;
  final Story book;

  const ReaderEpubLoader(this.prefs, this.book);

  /// Mở + giải nén epub cho cuốn [book]; `null` nếu chưa tải hoặc đọc lỗi
  /// (bỏ qua — đọc offline lỗi thì vẫn tải mạng như thường).
  Future<LoadedEpub?> load() async {
    try {
      final path = prefs.epubSettings.path;
      final file = const EpubStore().epubFile(
        Directory(path),
        book.name,
        book.id,
      );
      if (!await file.exists()) return null;
      return await Isolate.run(() => const EpubStore().load(file));
    } catch (_) {
      return null;
    }
  }

  /// Dựng lại [ChapterContent] từ epub cho chương [id], `null` nếu chưa tải.
  ///
  /// Giải mã xhtml chương (regex quét toàn bộ html) là CPU nặng theo từng chương
  /// — chạy trong isolate để không giật khung hình khi mở chương offline.
  Future<ChapterContent?> chapter(LoadedEpub loaded, String id) async {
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
}
