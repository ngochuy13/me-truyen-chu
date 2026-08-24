import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../madara/madara_backend.dart';
import '../madara/madara_site.dart';

/// Nguồn `truyendichfree.com` — WordPress Madara, prefix `/manga/`.
///
/// Toàn bộ logic dùng chung [`MadaraBackend`](../madara/madara_backend.dart);
/// file này chỉ khai cấu hình site + nhãn.
const NovelSource kTruyenDichFreeSource = NovelSource(
  id: 'truyendichfree', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Dịch Free',
  host: 'truyendichfree.com',
  description: 'Truyện chữ tiếng Việt (Madara)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false, // genre page không lọc status riêng
    categoryFilter: false, // home không trả danh sách thể loại để liệt kê
    search: true,
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => _Backend(site: kTruyenDichFreeSite);

/// Backend riêng chỉ để đè [MadaraBackend.logName] gọn trong log.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'TruyenDichFree';
}
