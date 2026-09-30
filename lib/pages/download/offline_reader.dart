import 'dart:io';
import 'dart:isolate';

import '../../models/chapter.dart';
import '../../models/story.dart';
import '../../services/epub/epub_library.dart';
import '../../services/epub/epub_manifest.dart';
import '../../services/epub/epub_store.dart';
import '../../services/metruyen_api.dart';
import '../../services/prefs.dart';
import '../reader_page.dart';

/// Dựng màn đọc offline cho một truyện đã tải: Story + danh sách chương lấy từ
/// manifest, mở ĐÚNG chương đang đọc dở (không nhảy về chương 1, khỏi ghi đè
/// tiến độ).
///
/// [api] phải là facade của đúng nguồn của [book] — id chương và tiến độ gắn
/// theo nguồn. Trả `null` khi file chưa có chương nào đọc được.
Future<ReaderPage?> buildOfflineReader({
  required DownloadedBook book,
  required MeTruyenApi api,
  required Prefs prefs,
}) async {
  // Đọc + giải nén manifest về chạy ngoài main isolate (inflate cả file +
  // jsonDecode) — khoảnh khắc này đang chờ mở reader, đừng nghẽn frame UI.
  final path = book.path;
  final manifest = await Isolate.run(
    () => const EpubStore().readManifestSync(File(path)),
  );
  if (manifest == null) return null;
  final firstDone = manifest.chapters.where((c) => c.downloaded).firstOrNull;
  if (firstDone == null) return null;
  return ReaderPage(
    api: api,
    prefs: prefs,
    chapterId: await _resumeChapterId(api, manifest, firstDone.id),
    book: _storyOf(manifest),
    chapters: _chaptersOf(manifest),
  );
}

/// Chương mở lại: ưu tiên chương đang đọc dở (nếu có trong sổ), không thì
/// chương [fallback]. Bọc lỗi vì tra tiến độ có thể cần mạng.
Future<String> _resumeChapterId(
  MeTruyenApi api,
  EpubManifest manifest,
  String fallback,
) async {
  try {
    final cid = (await api.fetchBookProgress(manifest.bookId))?.chapterId;
    if (cid != null &&
        cid.isNotEmpty &&
        manifest.chapters.any((c) => c.id == cid)) {
      return cid;
    }
  } catch (_) {
    /* offline / lỗi -> dùng fallback */
  }
  return fallback;
}

Story _storyOf(EpubManifest m) => Story(
  id: m.bookId,
  name: m.title,
  slug: '',
  synopsis: '',
  author: m.author,
  statusName: '',
  latestIndex: m.totalCount,
  poster: Poster(url: m.coverUrl),
);

List<Chapter> _chaptersOf(EpubManifest m) => [
  for (final c in m.chapters)
    Chapter(
      id: c.id,
      name: c.name,
      index: c.index,
      wordCount: 0,
      viewCount: 0,
      isLocked: c.locked,
    ),
];
