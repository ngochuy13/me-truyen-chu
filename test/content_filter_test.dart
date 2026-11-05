import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/backup.dart';
import 'package:metruyen_moi/services/content_filter.dart';
import 'package:metruyen_moi/services/prefs.dart';

ContentRule _rule(
  String find, {
  String replace = '',
  bool regex = false,
  bool enabled = true,
  int id = 1,
}) => ContentRule(
  id: id,
  find: find,
  replace: replace,
  regex: regex,
  enabled: enabled,
);

Future<Prefs> _freshDevice() async {
  SharedPreferences.setMockInitialValues({});
  return Prefs.load();
}

/// Bộ lọc chữ rác: phải dẹp được watermark mà không nuốt nhầm nội dung, và
/// quy tắc hỏng không được làm sập trình đọc.
void main() {
  group('ContentFilter', () {
    test('cụm chữ thường: không phân biệt hoa/thường, xoá đi', () {
      final f = ContentFilter([_rule('truyenfull.vn')]);
      expect(f.apply(['Hắn bước vào. Nguồn: TruyenFull.VN']), [
        'Hắn bước vào. Nguồn:',
      ]);
    });

    test('cụm chữ có ký tự đặc biệt regex vẫn khớp nguyên văn', () {
      final f = ContentFilter([_rule('(*) Đọc tại abc.com')]);
      expect(f.apply(['A (*) Đọc tại abc.com B']), ['A  B']);
    });

    test('đoạn bị lọc trắng trơn thì bỏ hẳn', () {
      final f = ContentFilter([_rule('Mời bạn đọc tại xyz.com')]);
      expect(f.apply(['Một', 'Mời bạn đọc tại xyz.com', 'Hai']), [
        'Một',
        'Hai',
      ]);
    });

    test(r'regex thay thế giữ được nhóm $1', () {
      final f = ContentFilter([
        _rule(r'Chương\s+(\d+)\s*-\s*', replace: r'C$1: ', regex: true),
      ]);
      expect(f.apply(['Chương 12 - Gặp lại']), ['C12: Gặp lại']);
    });

    test('quy tắc tắt hoặc regex hỏng thì bỏ qua, không sập', () {
      final f = ContentFilter([
        _rule('Một', enabled: false),
        _rule('([', regex: true, id: 2),
      ]);
      expect(f.isEmpty, isTrue);
      expect(f.apply(['Một']), ['Một']);
    });

    test('validate báo lỗi regex sai và chữ rỗng', () {
      expect(ContentRule.validate('  ', regex: false), isNotNull);
      expect(ContentRule.validate('([', regex: true), isNotNull);
      expect(ContentRule.validate('([', regex: false), isNull);
      expect(ContentRule.validate(r'\d+', regex: true), isNull);
    });
  });

  group('ContentRuleStore', () {
    test('thêm, sửa, xoá — mỗi lần đổi đều bắn revision', () async {
      final prefs = await _freshDevice();
      final store = prefs.contentRules;
      var bumps = 0;
      store.revision.addListener(() => bumps++);

      await store.upsert(_rule('rác'));
      await store.upsert(_rule('rác', replace: '*'));
      expect(store.rules.single.replace, '*');

      await store.upsert(_rule('khác', id: 2));
      expect(store.rules, hasLength(2));

      await store.remove(store.rules.first);
      expect(store.rules.single.find, 'khác');
      expect(bumps, 4);
    });

    test('dữ liệu hỏng trong prefs -> coi như chưa có quy tắc', () async {
      SharedPreferences.setMockInitialValues({
        'reader_content_rules': '{không phải json',
      });
      final prefs = await Prefs.load();
      expect(prefs.contentRules.rules, isEmpty);
    });

    test('đi theo gói sao lưu khi phục hồi cài đặt', () async {
      final a = await _freshDevice();
      await a.contentRules.upsert(_rule(r'\[QC\]', regex: true));
      final json = BackupService(a).exportJson();

      final b = await _freshDevice();
      await BackupService(
        b,
      ).import(BackupService.decode(json), restoreSettings: true);
      expect(b.contentRules.rules.single.find, r'\[QC\]');
      expect(b.contentRules.rules.single.regex, isTrue);
    });
  });
}
