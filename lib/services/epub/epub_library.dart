import 'dart:io';
import 'dart:isolate';

import '../../models/story.dart';
import 'epub_store.dart';

/// Một truyện đã tải về máy (đọc từ thư mục epub).
class DownloadedBook {
  final String title;
  final String author;
  final String bookId;
  final String source;
  final String? coverUrl;
  final int done;
  final int total;

  /// Số thứ tự chương cuối cùng trong sổ — so với số chương mới nhất của nguồn
  /// để biết truyện có chương mới chưa.
  final int lastIndex;

  /// Còn chương chưa tải và chưa bị khoá (VIP/lỗi mãi) — tải tiếp là có thêm.
  /// Khác `!complete`: truyện kẹt chương khoá thì thiếu mãi mà chẳng tải được.
  final bool hasPending;
  final String path;
  final int sizeBytes;

  const DownloadedBook({
    required this.title,
    required this.author,
    required this.bookId,
    required this.source,
    required this.coverUrl,
    required this.done,
    required this.total,
    required this.lastIndex,
    required this.hasPending,
    required this.path,
    required this.sizeBytes,
  });

  bool get complete => total > 0 && done >= total;

  /// Story tối thiểu để xếp vào hàng đợi tải — service tự liệt kê chương lại.
  Story toStory() => Story(
    id: bookId,
    name: title,
    slug: '',
    synopsis: '',
    author: author,
    statusName: '',
    latestIndex: lastIndex,
    poster: Poster(url: coverUrl),
  );
}

/// Xoá mọi file `.epub` trong [path]; trả số file đã xoá được.
Future<int> deleteEpubLibrary(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) return 0;
  var count = 0;
  await for (final e in dir.list()) {
    if (e is! File || !e.path.toLowerCase().endsWith('.epub')) continue;
    try {
      await e.delete();
      count++;
    } catch (_) {}
  }
  return count;
}

/// Quét thư mục [path] ngoài main isolate: liệt kê `.epub` + giải nén manifest,
/// sắp theo tên truyện.
///
/// Closure gửi sang isolate chỉ được bắt biến cục bộ — chạm vào field của
/// State/service là bắt luôn `this` và Isolate.run ném "object is unsendable".
Future<List<DownloadedBook>> scanEpubLibrary(String path) {
  return Isolate.run(() {
    final result = <DownloadedBook>[];
    final dir = Directory(path);
    if (!dir.existsSync()) return result;
    const store = EpubStore();
    for (final e in dir.listSync()) {
      if (e is! File || !e.path.toLowerCase().endsWith('.epub')) continue;
      final m = store.readManifestSync(e);
      if (m == null) continue;
      result.add(
        DownloadedBook(
          title: m.title,
          author: m.author,
          bookId: m.bookId,
          source: m.source,
          coverUrl: m.coverUrl,
          done: m.doneCount,
          total: m.totalCount,
          lastIndex: m.chapters.isEmpty ? 0 : m.chapters.last.index,
          hasPending: m.hasPending,
          path: e.path,
          sizeBytes: e.lengthSync(),
        ),
      );
    }
    result.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return result;
  });
}
