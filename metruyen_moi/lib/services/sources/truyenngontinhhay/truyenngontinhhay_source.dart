import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../madara/madara_backend.dart';
import '../madara/madara_site.dart';

/// Nguồn `truyenngontinhhay.net` — WordPress Madara, prefix `/truyen/`.
const NovelSource kTruyenNgontinhHaySource = NovelSource(
  id: 'truyenngontinhhay', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Ngôn Tình Hay',
  host: 'truyenngontinhhay.net',
  description: 'Truyện ngôn tình (Madara)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: false, // home không trả danh sách thể loại để liệt kê
    search: true,
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => _Backend(site: kTruyenNgontinhHaySite);

/// Backend riêng chỉ để đè [MadaraBackend.logName] gọn trong log.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'TruyenNgontinhHay';
}
