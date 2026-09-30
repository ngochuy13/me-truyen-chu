import '../../../models/story.dart';
import '../../../utils/vietnamese.dart';
import 'shinigamilnteam_site.dart';

/// Tải một trang danh sách: đường dẫn **chưa mã hoá** + số trang -> thẻ truyện.
typedef ShinigamiLnPageLoader =
    Future<List<Story>> Function(String base, int page);

/// Những gì cần **cả danh mục** mà site không có endpoint riêng:
///
/// - **Tìm kiếm**: `/tim-kiem` là Google CSE (JS) -> gom hết tiểu thuyết
///   (`/tieu-thuyet` + `/tu-sang-tac`, cỡ ~50 bộ / 6–7 trang) rồi lọc tên
///   tại máy.
/// - **Lọc truyện tranh**: trang thể loại / tình trạng trộn cả truyện tranh
///   (chương toàn ảnh, app không đọc được) mà thẻ không ghi loại -> lấy tập id
///   từ `/truyen-tranh` (~2 trang) để loại ra.
///
/// Nhớ kết quả theo vòng đời backend (đổi nguồn là dựng lại) — danh mục nhỏ và
/// hiếm đổi. Chỉ nhớ khi tải **thành công** (lỗi mạng thì lần sau tải lại).
class ShinigamiLnCatalog {
  ShinigamiLnCatalog(this._load);

  final ShinigamiLnPageLoader _load;

  /// Chặn vòng lặp nếu site đổi kiểu phân trang (quá trang cuối hết rỗng).
  static const int _maxPages = 30;

  List<Story>? _novels;
  Set<String>? _mangaIds;

  /// Tiểu thuyết có tên chứa [keyword] (so không dấu, không phân biệt hoa).
  Future<List<Story>> search(String keyword) async {
    final q = foldForMatch(keyword);
    if (q.isEmpty) return const [];
    final all = _novels ??= await _novelList();
    return all.where((s) => foldForMatch(s.name).contains(q)).toList();
  }

  /// Bỏ truyện tranh khỏi một trang thể loại / tình trạng.
  Future<List<Story>> withoutManga(List<Story> stories) async {
    if (stories.isEmpty) return stories;
    final manga = _mangaIds ??= {
      for (final s in await _allPages(ShinigamiLnSite.mangaListPath)) s.id,
    };
    return stories.where((s) => !manga.contains(s.id)).toList();
  }

  Future<List<Story>> _novelList() async {
    final lists = await Future.wait([
      _allPages(ShinigamiLnSite.novelListPath),
      _allPages(ShinigamiLnSite.originalListPath),
    ]);
    final seen = <String>{};
    return [
      for (final list in lists)
        for (final s in list)
          if (seen.add(s.id)) s,
    ];
  }

  Future<List<Story>> _allPages(String base) async {
    final out = <Story>[];
    for (var page = 1; page <= _maxPages; page++) {
      final items = await _load(base, page);
      if (items.isEmpty) break;
      out.addAll(items);
    }
    return out;
  }
}
