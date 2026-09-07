import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_backend.dart';
import 'package:metruyen_moi/services/sources/truyendoc/truyendoc_site.dart';

/// Live smoke test cho **truyendoc.vn** — hiện đang **DEAD**.
///
/// Site đã rebuild từ WordPress sang Laravel skeleton rỗng (default Breeze,
/// `<title>Laravel</title>`, "Chưa có truyện nào phù hợp" — kho trống, mọi
/// đường nội dung 404). Không còn nội dung để cào nên nguồn đã **gỡ khỏi
/// SourceRegistry.all** (`inApp:false` trong registry). Test giờ đảo vai: xác
/// nhận backend cào về kho rỗng (đúng trạng thái dead) chứ không còn mong đợi
/// có truyện. Nếu site sống lại với nội dung thật thì test này sẽ fail và báo
/// ta khôi phục nguồn. Xem doc/sources/CHANGELOG.md 2026-09-04 (lượt 6).
void main() {
  final backend = TruyenDocBackend(site: kTruyenDocSite);

  test('live browse trả kho rỗng (site đang dead, không còn truyện)', () async {
    final stories = await backend.fetchStories(filter: const StoryFilter());
    // Nguồn đã gỡ vì site rỗng — kỳ vọng không còn truyện nào cào được.
    expect(
      stories,
      isEmpty,
      reason: 'truyendoc.vn đã có truyện trở lại — khôi phục SourceRegistry',
    );
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'detail của slug bất kỳ phải báo lỗi (không còn trang truyện)',
    () async {
      expect(
        () => backend.fetchStoryDetail('test-slug'),
        throwsA(isA<ApiException>()),
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
