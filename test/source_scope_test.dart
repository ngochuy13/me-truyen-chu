import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/feed_cache.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/source/source_capabilities.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/utils/vietnamese.dart';

/// Phạm vi gom nguồn: tập nguồn đang bật, khả năng gộp của cả nhóm, và khoá
/// cache đi kèm tập đó.
void main() {
  group('Prefs.activeSources', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('mặc định là toàn bộ registry', () async {
      final prefs = await Prefs.load();

      expect(prefs.activeSources, hasLength(SourceRegistry.all.length));
    });

    test('tắt một nguồn thì nó rời phạm vi gom', () async {
      final prefs = await Prefs.load();
      // Không tắt được nguồn đang đăng nhập, nên chọn một nguồn khác.
      final victim = SourceRegistry.all.firstWhere(
        (s) => s.id != prefs.source.id,
      );

      await prefs.setSourceHidden(victim.id, true);

      expect(prefs.activeSources.map((s) => s.id), isNot(contains(victim.id)));
      expect(prefs.activeSources, hasLength(SourceRegistry.all.length - 1));
    });
  });

  group('activeSourcesRevision', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('bật/tắt một nguồn là bắn tín hiệu cho trang chủ dựng lại', () async {
      final prefs = await Prefs.load();
      final victim = SourceRegistry.all.firstWhere(
        (s) => s.id != prefs.source.id,
      );
      var beats = 0;
      prefs.activeSourcesRevision.addListener(() => beats++);

      await prefs.setSourceHidden(victim.id, true);
      await prefs.setSourceHidden(victim.id, false);

      expect(beats, 2);
    });

    test(
      'bấm lại đúng trạng thái đang có thì không bắn tín hiệu thừa',
      () async {
        final prefs = await Prefs.load();
        final victim = SourceRegistry.all.firstWhere(
          (s) => s.id != prefs.source.id,
        );
        await prefs.setSourceHidden(victim.id, true);
        var beats = 0;
        prefs.activeSourcesRevision.addListener(() => beats++);

        await prefs.setSourceHidden(victim.id, true);

        expect(
          beats,
          0,
          reason: 'không có gì đổi -> đừng tải lại cả trang chủ',
        );
      },
    );

    test('nguồn đang đăng nhập không tắt được -> không tín hiệu', () async {
      final prefs = await Prefs.load();
      var beats = 0;
      prefs.activeSourcesRevision.addListener(() => beats++);

      await prefs.setSourceHidden(prefs.source.id, true);

      expect(beats, 0);
    });
  });

  group('SourceCapabilities.union', () {
    test('làm được ở một nguồn là cả nhóm hiện điều khiển đó', () {
      final union = SourceCapabilities.union(const [
        SourceCapabilities(genderFilter: false, categoryFilter: false),
        SourceCapabilities(genderFilter: true, categoryFilter: false),
      ]);

      expect(union.genderFilter, isTrue);
      expect(union.categoryFilter, isFalse);
    });

    test('kiểu sắp xếp gộp lại nhưng giữ thứ tự khai trong enum', () {
      final union = SourceCapabilities.union(const [
        SourceCapabilities(sorts: [SortOption.topRated, SortOption.latest]),
        SourceCapabilities(sorts: [SortOption.mostRead]),
      ]);

      expect(union.sorts, [
        SortOption.latest,
        SortOption.mostRead,
        SortOption.topRated,
      ]);
    });

    test('nhóm rỗng -> khả năng mặc định, không nổ', () {
      expect(SourceCapabilities.union(const []).sorts, SortOption.values);
    });
  });

  group('FeedCache.scopeKey', () {
    test('cùng tập nguồn -> cùng khoá, bất kể thứ tự', () {
      expect(
        FeedCache.scopeKey(['a', 'b', 'c']),
        FeedCache.scopeKey(['c', 'a', 'b']),
      );
    });

    test('bật/tắt một nguồn là đổi khoá -> không lấy nhầm cache cũ', () {
      expect(
        FeedCache.scopeKey(['a', 'b', 'c']),
        isNot(FeedCache.scopeKey(['a', 'b'])),
      );
    });

    test('khoá an toàn để làm tên file', () {
      expect(FeedCache.scopeKey(['a/b', 'c:d']), matches(r'^[A-Za-z0-9._-]+$'));
    });
  });

  group('so khớp không dấu', () {
    test('bỏ dấu tiếng Việt', () {
      expect(stripDiacritics('Đấu Phá Thương Khung'), 'Dau Pha Thuong Khung');
      expect(stripDiacritics('nguyễn ĐỨC'), 'nguyen DUC');
    });

    test('chuẩn hoá để so khớp: bỏ dấu, thường hoá, gom dấu câu', () {
      expect(
        foldForMatch('Đấu La Đại Lục (Bản Dịch)'),
        'dau la dai luc ban dich',
      );
      expect(foldForMatch('dau-la-dai-luc'), 'dau la dai luc');
      expect(foldForMatch('  ???  '), '');
    });
  });
}
