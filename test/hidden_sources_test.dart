import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/json.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

Future<Prefs> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return Prefs.load();
}

/// Danh sách nguồn là site ngoài: có site chết hẳn, có site đổi tên miền rồi
/// không bao giờ trả dữ liệu nữa. Người dùng giấu chúng đi cho gọn — nên hai
/// điều phải đúng tuyệt đối: **giấu được thứ chết**, và **không bao giờ tự nhốt
/// mình** vào một danh sách rỗng hay một nguồn đang dùng mà không thấy đâu.
void main() {
  final a = SourceRegistry.all[0];
  final b = SourceRegistry.all[1];
  final c = SourceRegistry.all[2];

  group('giấu / hiện lại nguồn', () {
    test('mặc định không giấu gì', () async {
      final p = await _prefs();
      expect(p.hiddenSources, isEmpty);
      expect(p.visibleSources.length, SourceRegistry.all.length);
    });

    test(
      'giấu rồi thì biến khỏi danh sách hiện ra, hiện lại thì quay về',
      () async {
        final p = await _prefs();
        await p.saveSource(a);

        expect(await p.setSourceHidden(b.id, true), isTrue);
        expect(p.hiddenSources, {b.id});
        expect(p.visibleSources.map((s) => s.id), isNot(contains(b.id)));

        expect(await p.setSourceHidden(b.id, false), isTrue);
        expect(p.hiddenSources, isEmpty);
        expect(p.visibleSources.map((s) => s.id), contains(b.id));
      },
    );

    test('giấu hai lần liên tiếp không ghi thêm gì', () async {
      final p = await _prefs();
      await p.saveSource(a);
      expect(await p.setSourceHidden(b.id, true), isTrue);
      expect(await p.setSourceHidden(b.id, true), isFalse);
      expect(p.hiddenSources, {b.id});
    });

    test('hiện lại nguồn vốn không bị giấu là không-làm-gì', () async {
      final p = await _prefs();
      expect(await p.setSourceHidden(b.id, false), isFalse);
      expect(p.hiddenSources, isEmpty);
    });

    test('không giấu được nguồn đang dùng', () async {
      final p = await _prefs();
      await p.saveSource(a);
      expect(await p.setSourceHidden(a.id, true), isFalse);
      expect(p.hiddenSources, isEmpty);
      expect(p.visibleSources.map((s) => s.id), contains(a.id));
    });

    test('nguồn đang dùng vẫn hiện dù nằm trong danh sách giấu', () async {
      // Xảy ra thật khi phục hồi file sao lưu của máy khác: máy đó giấu đúng
      // nguồn máy này đang chạy. Giấu nốt thì không còn dòng nào sáng lên để
      // biết mình đang ở nguồn nào, và cũng không còn cách đổi sang nguồn khác.
      final p = await _prefs();
      await p.saveSource(a);
      await p.setSourceHidden(b.id, true);
      await p.saveSource(b);
      expect(p.hiddenSources, {b.id});
      expect(p.visibleSources.map((s) => s.id), contains(b.id));
    });

    test('luôn còn ít nhất một nguồn hiện ra dù giấu sạch', () async {
      final p = await _prefs();
      await p.saveSource(a);
      for (final s in SourceRegistry.all) {
        await p.setSourceHidden(s.id, true);
      }
      expect(p.visibleSources.map((s) => s.id), [a.id]);
    });
  });

  group('sao lưu', () {
    test('xuất kèm danh sách đã giấu', () async {
      final p = await _prefs();
      await p.saveSource(a);
      await p.setSourceHidden(c.id, true);
      await p.setSourceHidden(b.id, true);
      expect(p.exportSettings()['hiddenSources'], [b.id, c.id]..sort());
    });

    test('nhập ghi đè danh sách đã giấu', () async {
      final p = await _prefs();
      await p.saveSource(a);
      await p.setSourceHidden(b.id, true);
      await p.restoreSettings({
        'hiddenSources': [c.id],
      });
      expect(p.hiddenSources, {c.id});
    });

    test('file cũ không có khoá thì giữ nguyên cái đang có', () async {
      final p = await _prefs();
      await p.saveSource(a);
      await p.setSourceHidden(b.id, true);
      await p.restoreSettings({});
      expect(p.hiddenSources, {b.id});
    });

    test('nhánh đè cũng đặt dấu thời gian cho vòng đồng bộ sau', () async {
      // Không có dấu thì lượt "đè" thua ngay ở vòng đồng bộ kế: máy kia còn giữ
      // dấu cũ và sẽ kéo nguyên trạng thái cũ trở lại.
      final p = await _prefs();
      await p.restoreSettings({
        'hiddenSources': [b.id],
      });
      expect(p.hiddenSourcesAt[b.id], greaterThan(0));
    });

    test('bỏ id rỗng và id trùng trong file sao lưu', () async {
      final p = await _prefs();
      await p.restoreSettings({
        'hiddenSources': [b.id, '  ', b.id, ''],
      });
      expect(p.hiddenSources, {b.id});
    });
  });

  /// Trộn theo dấu thời gian **từng nguồn** — đây là phần chạy ở mỗi lượt đồng
  /// bộ, kể cả khi người dùng không phục hồi cài đặt.
  group('trộn danh sách đã ẩn (đồng bộ)', () {
    /// Gói `settings` như máy kia đẩy lên.
    JsonMap remote(List<String> ids, [Map<String, int> at = const {}]) => {
      'hiddenSources': ids,
      'hiddenSourcesAt': at,
    };

    test('nhận nguồn máy kia đã ẩn', () async {
      final p = await _prefs();
      expect(await p.mergeHiddenSources(remote([b.id], {b.id: 100})), 1);
      expect(p.hiddenSources, {b.id});
    });

    test('hai máy ẩn hai nguồn khác nhau thì giữ cả hai', () async {
      final p = await _prefs();
      await p.setSourceHidden(b.id, true);
      expect(await p.mergeHiddenSources(remote([c.id], {c.id: 100})), 1);
      expect(p.hiddenSources, {b.id, c.id});
    });

    test('vừa hiện lại ở máy này thì máy kia không ẩn lại được', () async {
      // Đây là chỗ mà "trộn kiểu hợp hai tập" hỏng: máy kia vẫn đang ẩn nguồn
      // đó, vòng sau nó sẽ ẩn lại và người dùng không bao giờ bỏ ẩn được.
      final p = await _prefs();
      await p.setSourceHidden(b.id, true);
      final hiddenAt = p.hiddenSourcesAt[b.id]!;
      await p.setSourceHidden(b.id, false);

      expect(await p.mergeHiddenSources(remote([b.id], {b.id: hiddenAt})), 0);
      expect(p.hiddenSources, isEmpty);
    });

    test('máy kia ra tay sau thì máy kia thắng', () async {
      final p = await _prefs();
      await p.setSourceHidden(b.id, true);
      await p.setSourceHidden(b.id, false);
      final later = p.hiddenSourcesAt[b.id]! + 1000;

      expect(await p.mergeHiddenSources(remote([b.id], {b.id: later})), 1);
      expect(p.hiddenSources, {b.id});
    });

    test(
      'gói của bản app cũ (không có dấu) vẫn ẩn được thứ chưa đụng',
      () async {
        final p = await _prefs();
        expect(await p.mergeHiddenSources(remote([b.id])), 1);
        expect(p.hiddenSources, {b.id});
      },
    );

    test('gói của bản app cũ không lôi lại thứ vừa hiện lại', () async {
      final p = await _prefs();
      await p.setSourceHidden(b.id, true);
      await p.setSourceHidden(b.id, false);
      expect(await p.mergeHiddenSources(remote([b.id])), 0);
      expect(p.hiddenSources, isEmpty);
    });

    test('trộn đi trộn lại cùng một gói không đổi gì thêm', () async {
      final p = await _prefs();
      final data = remote([b.id, c.id], {b.id: 100, c.id: 200});
      expect(await p.mergeHiddenSources(data), 2);
      expect(await p.mergeHiddenSources(data), 0);
      expect(p.hiddenSources, {b.id, c.id});
    });

    test('gói không có khoá nào thì không đụng gì', () async {
      final p = await _prefs();
      await p.setSourceHidden(b.id, true);
      expect(await p.mergeHiddenSources({}), 0);
      expect(p.hiddenSources, {b.id});
    });
  });
}
