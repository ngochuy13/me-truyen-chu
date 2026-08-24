import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../madara/madara_backend.dart';
import '../madara/madara_site.dart';

/// Nguồn `truyenchu.net` — WordPress Madara, prefix `/truyen/`.
const NovelSource kTruyenChuNetSource = NovelSource(
  id: 'truyenchu', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Chữ Net',
  host: 'truyenchu.net',
  description: 'Truyện chữ tiếng Việt (Madara)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: true, // /the-loai/{slug}/
    search: true,
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => _Backend(site: kTruyenChuNetSite);

/// Backend riêng chỉ để đè [MadaraBackend.logName] gọn trong log.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'TruyenChuNet';
}
