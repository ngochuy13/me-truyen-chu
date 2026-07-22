import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/source/novel_source.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

/// Hợp đồng mà mọi nguồn (kể cả nguồn thêm sau này) phải giữ.
void main() {
  test('id không trùng nhau', () {
    final ids = SourceRegistry.all.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'trùng id -> đè phiên nhau');
  });

  test('mô tả đủ để hiện trong bộ chọn nguồn', () {
    for (final s in SourceRegistry.all) {
      expect(s.id, isNotEmpty);
      expect(s.label, isNotEmpty, reason: '${s.id} thiếu nhãn');
      expect(s.host, isNotEmpty, reason: '${s.id} thiếu host');
    }
  });

  test('build() dựng được client và không dùng chung instance', () {
    for (final s in SourceRegistry.all) {
      final a = s.build();
      final b = s.build();
      expect(identical(a, b), isFalse, reason: '${s.id} trả về singleton');
      a.dispose();
      b.dispose();
    }
  });

  test('byId tra đúng nguồn, id lạ -> fallback', () {
    for (final s in SourceRegistry.all) {
      expect(SourceRegistry.byId(s.id), s);
    }
    expect(SourceRegistry.byId('nguon-da-go'), SourceRegistry.fallback);
    expect(SourceRegistry.byId(null), SourceRegistry.fallback);
  });

  test('fallback nằm trong danh bạ', () {
    expect(SourceRegistry.all, contains(SourceRegistry.fallback));
  });

  test('so sánh theo id', () {
    const a = NovelSource(
      id: 'x',
      label: 'A',
      host: 'a.test',
      description: '',
      build: _neverBuilt,
    );
    const b = NovelSource(
      id: 'x',
      label: 'B khác nhãn',
      host: 'b.test',
      description: '',
      build: _neverBuilt,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}

Never _neverBuilt() => throw UnimplementedError();
