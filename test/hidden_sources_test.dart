import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    test('bỏ id rỗng và id trùng trong file sao lưu', () async {
      final p = await _prefs();
      await p.restoreSettings({
        'hiddenSources': [b.id, '  ', b.id, ''],
      });
      expect(p.hiddenSources, {b.id});
    });
  });
}
