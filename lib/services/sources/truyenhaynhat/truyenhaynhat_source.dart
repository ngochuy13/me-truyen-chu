import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../madara/madara_backend.dart';
import '../madara/madara_site.dart';

/// Nguồn `truyenhaynhat.com` — WordPress Madara, prefix `/truyen/`. Đường thể
/// loại `/theloai/` + tác giả `/tacgia/` (không gạch nối) khác khuôn thường
/// gặp — parser engine Madara đã mở rộng chấp cả hai.
const NovelSource kTruyenHayNhatSource = NovelSource(
  id: 'truyenhaynhat', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Truyện Hay Nhất',
  host: 'truyenhaynhat.com',
  description: 'Truyện ngôn tình tiếng Việt (Madara)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false,
    categoryFilter: true, // /theloai/{slug}/
    search: true, // ?s={keyword}&post_type=wp-manga
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => _Backend(site: kTruyenHayNhatSite);

/// Backend riêng chỉ để đè [MadaraBackend.logName] gọn trong log.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'TruyenHayNhat';
}
