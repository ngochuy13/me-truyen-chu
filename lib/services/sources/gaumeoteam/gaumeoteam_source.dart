import '../../api_types.dart';
import '../../novel_backend.dart';
import '../../source/novel_source.dart';
import '../../source/source_capabilities.dart';
import '../madara/madara_backend.dart';
import '../madara/madara_site.dart';

/// Nguồn `gaumeoteam.com` — nhóm tự dịch tiểu thuyết BL Hàn (có truyện 18+),
/// WordPress Madara prefix `/manga/`.
///
/// Toàn bộ logic dùng chung [`MadaraBackend`](../madara/madara_backend.dart);
/// file này chỉ khai cấu hình site + nhãn.
const NovelSource kGauMeoTeamSource = NovelSource(
  id: 'gaumeoteam', // ⚠️ KHÔNG đổi sau khi phát hành
  label: 'Gấu Mèo Team',
  host: 'gaumeoteam.com',
  description: 'Tiểu thuyết BL Hàn dịch (Madara)',
  capabilities: SourceCapabilities(
    sorts: [SortOption.latest],
    register: false,
    ranking: false,
    statusFilter: false, // không có trang lọc trạng thái riêng
    // Menu "thể loại" của site trộn cả trạng thái (Đang tiến hành, Hoàn
    // thành) và lặp mục — liệt kê ra chỉ gây rối.
    categoryFilter: false,
    search: true,
    readingSync: false,
  ),
  build: _build,
);

NovelBackend _build() => _Backend(site: kGauMeoTeamSite);

/// Backend riêng chỉ để đè [MadaraBackend.logName] gọn trong log.
class _Backend extends MadaraBackend {
  _Backend({required super.site});

  @override
  String get logName => 'GauMeoTeam';
}
