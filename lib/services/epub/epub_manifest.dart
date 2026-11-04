import '../../models/chapter.dart';
import '../../models/story.dart';

/// Một chương trong file epub: giữ trạng thái đã tải hay chưa để lần sau bỏ qua.
class EpubChapterEntry {
  final String id;
  final int index; // 1-based
  String name;
  bool downloaded; // đã có nội dung trong epub
  bool locked; // VIP/không lấy được -> khỏi tải lại

  EpubChapterEntry({
    required this.id,
    required this.index,
    this.name = '',
    this.downloaded = false,
    this.locked = false,
  });

  /// Còn phải tải: chưa có nội dung và không bị khoá.
  bool get pending => !downloaded && !locked;

  factory EpubChapterEntry.fromJson(Map<String, dynamic> j) => EpubChapterEntry(
    id: j['id']?.toString() ?? '',
    index: (j['index'] as num?)?.toInt() ?? 0,
    name: j['name']?.toString() ?? '',
    downloaded: j['downloaded'] == true,
    locked: j['locked'] == true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'index': index,
    'name': name,
    'downloaded': downloaded,
    'locked': locked,
  };
}

/// Sổ theo dõi nằm ngay trong epub (`OEBPS/metruyen.json`) — là nguồn sự thật
/// để biết chương nào đã tải, tải tiếp từ đâu sau khi tắt/mở lại app.
class EpubManifest {
  final String source;
  final String bookId;
  String title;
  String author;
  String? coverUrl;
  final List<EpubChapterEntry> chapters; // luôn sắp theo `index` tăng dần

  EpubManifest({
    required this.source,
    required this.bookId,
    required this.title,
    required this.author,
    this.coverUrl,
    List<EpubChapterEntry>? chapters,
  }) : chapters = chapters ?? [];

  factory EpubManifest.fresh(String source, Story book) => EpubManifest(
    source: source,
    bookId: book.id,
    title: book.name,
    author: book.author,
    coverUrl: book.poster.url,
  );

  int get totalCount => chapters.length;
  int get doneCount => chapters.where((c) => c.downloaded).length;

  /// Các chương còn phải tải, theo thứ tự.
  List<EpubChapterEntry> get pending =>
      chapters.where((c) => c.pending).toList();

  bool get hasPending => chapters.any((c) => c.pending);

  /// Các chương có index nằm trong cửa sổ `[from, from+count)`. `count == null`
  /// = tới hết. Dùng cho lượt tải "N chương từ chương đang đọc" — chỉ quan tâm
  /// một dải, không phải toàn bộ sổ.
  List<EpubChapterEntry> _inRange(int? from, int? count) {
    if (from == null) return chapters;
    final end = count == null ? null : from + count;
    return chapters
        .where((c) => c.index >= from && (end == null || c.index < end))
        .toList();
  }

  /// Chương còn phải tải (chưa có nội dung & không khoá) **trong cửa sổ**.
  List<EpubChapterEntry> pendingWithin(int? from, int? count) =>
      _inRange(from, count).where((c) => c.pending).toList();

  /// Tổng chương **trong cửa sổ** (kể cả đã tải & khoá) — mẫu số của tiến độ.
  int totalWithin(int? from, int? count) => _inRange(from, count).length;

  /// Chương đã tải **trong cửa sổ** — tử số của tiến độ.
  int doneWithin(int? from, int? count) =>
      _inRange(from, count).where((c) => c.downloaded).length;

  /// Gộp danh sách chương mới lấy từ API vào sổ: thêm chương chưa có, cập nhật
  /// tên; giữ nguyên cờ đã-tải của chương cũ. Trả về chính nó cho tiện nối chuỗi.
  EpubManifest mergeChapters(List<Chapter> fresh) {
    final byId = {for (final c in chapters) c.id: c};
    for (final c in fresh) {
      final existing = byId[c.id];
      if (existing == null) {
        chapters.add(EpubChapterEntry(id: c.id, index: c.index, name: c.name));
      } else if (c.name.isNotEmpty) {
        existing.name = c.name;
      }
    }
    chapters.sort((a, b) => a.index.compareTo(b.index));
    return this;
  }

  factory EpubManifest.fromJson(Map<String, dynamic> j) => EpubManifest(
    source: j['source']?.toString() ?? '',
    bookId: j['bookId']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    author: j['author']?.toString() ?? '',
    coverUrl: j['coverUrl']?.toString(),
    chapters: [
      for (final e in (j['chapters'] as List? ?? const []))
        EpubChapterEntry.fromJson(Map<String, dynamic>.from(e as Map)),
    ]..sort((a, b) => a.index.compareTo(b.index)),
  );

  Map<String, dynamic> toJson() => {
    'source': source,
    'bookId': bookId,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'chapters': [for (final c in chapters) c.toJson()],
  };
}
