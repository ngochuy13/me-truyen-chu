import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'epub_builder.dart';
import 'epub_manifest.dart';

/// Trạng thái đọc lại được từ một file epub đã có trên đĩa.
class LoadedEpub {
  final EpubManifest manifest;
  final Map<int, String> chapters; // index -> xhtml đã tải
  final Uint8List? coverBytes;

  const LoadedEpub({
    required this.manifest,
    required this.chapters,
    this.coverBytes,
  });
}

/// Đọc/ghi file `.epub` trên đĩa. Ghi kiểu ghi-tạm-rồi-đổi-tên để không làm hỏng
/// file cũ nếu app tắt giữa chừng.
class EpubStore {
  const EpubStore();

  /// Đường dẫn epub cho một truyện trong [dir].
  File epubFile(Directory dir, String title, String bookId) {
    final safe = _safeName(title.isEmpty ? bookId : title);
    return File('${dir.path}${Platform.pathSeparator}$safe.epub');
  }

  /// Giải nén epub cũ để biết đã tải tới đâu; `null` nếu chưa có/không đọc được.
  Future<LoadedEpub?> load(File file) async {
    if (!await file.exists()) return null;
    try {
      final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
      final manifestFile = archive.findFile(EpubBuilder.manifestPath);
      if (manifestFile == null) return null;
      final manifest = EpubManifest.fromJson(
        jsonDecode(utf8.decode(manifestFile.content)) as Map<String, dynamic>,
      );
      final chapters = <int, String>{};
      Uint8List? cover;
      for (final f in archive.files) {
        if (!f.isFile) continue;
        final index = _chapterIndexOf(f.name);
        if (index != null) {
          chapters[index] = utf8.decode(f.content);
        } else if (f.name.startsWith('OEBPS/images/cover.')) {
          cover = f.content;
        }
      }
      return LoadedEpub(
        manifest: manifest,
        chapters: chapters,
        coverBytes: cover,
      );
    } catch (_) {
      // File hỏng -> coi như chưa có, sẽ dựng lại từ đầu.
      return null;
    }
  }

  /// Chỉ đọc sổ theo dõi (không giải nén nội dung chương) — nhẹ, để dựng danh
  /// sách truyện đã tải.
  Future<EpubManifest?> readManifest(File file) async {
    if (!await file.exists()) return null;
    try {
      final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
      final mf = archive.findFile(EpubBuilder.manifestPath);
      if (mf == null) return null;
      return EpubManifest.fromJson(
        jsonDecode(utf8.decode(mf.content)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// Bản đồng bộ — cho đoạn chạy ngoài main isolate (duyệt thư mục tải xuống),
  /// giải nén manifest + jsonDecode là CPU-heavy nên không nên chạy trên UI.
  EpubManifest? readManifestSync(File file) {
    try {
      final archive = ZipDecoder().decodeBytes(file.readAsBytesSync());
      final mf = archive.findFile(EpubBuilder.manifestPath);
      if (mf == null) return null;
      return EpubManifest.fromJson(
        jsonDecode(utf8.decode(mf.content)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  /// Dựng lại cả file epub từ sổ [manifest] + nội dung [chapters] rồi ghi.
  ///
  /// Zip-encode toàn bộ epub là thao tác CPU nặng — chạy trong isolate để
  /// không làm giật frame trong lúc đang cuộn/xem màn hình tải xuống.
  /// EpubManifest/EpubBuilder là lớp thuần Dart (không nắm tài nguyên hệ
  /// thống) nên isolate copy được nguyên vẹn.
  Future<void> writeBook(
    File file,
    EpubManifest manifest,
    Map<int, String> chapters,
    Uint8List? cover,
  ) async {
    final coverMime = (manifest.coverUrl ?? '').toLowerCase().endsWith('.png')
        ? 'image/png'
        : 'image/jpeg';
    final bytes = await Isolate.run(
      () => EpubBuilder.build(
        manifest: manifest,
        chapters: chapters,
        coverBytes: cover,
        coverMime: coverMime,
        modified: DateTime.now(),
      ),
    );
    await write(file, bytes);
  }

  Future<void> write(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  /// 'OEBPS/text/chap-000123.xhtml' -> 123 (null nếu không phải file chương).
  int? _chapterIndexOf(String name) {
    final m = RegExp(r'chap-(\d+)\.xhtml$').firstMatch(name);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  String _safeName(String s) {
    final cleaned = s
        .replaceAll(RegExp(r'[\\/:*?"<>|\r\n\t]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final capped = cleaned.length > 120
        ? cleaned.substring(0, 120).trim()
        : cleaned;
    return capped.isEmpty ? 'truyen' : capped;
  }
}
