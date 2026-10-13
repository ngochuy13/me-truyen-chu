import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

void main() {
  test('tim truyen tren moi nguon', () async {
    const queries = ['Kỷ Nguyên Gen', 'Đại Thời Đại Gen'];
    await Future.wait(SourceRegistry.all.where((s) => const ['tvtruyen', 'truyenyy', 'truyenchufun'].contains(s.id)).map((src) async {
      final b = src.build();
      try {
        final seen = <String>{};
        for (final q in queries) {
          final hits = await b.searchStories(q).timeout(const Duration(seconds: 25));
          for (final s in hits) {
            final n = s.name.toLowerCase();
            if (!(n.contains('kỷ nguyên gen') || n.contains('thời đại gen'))) continue;
            if (!seen.add(s.id)) continue;
            print('HIT  ${src.id} | ${s.name} | ${s.author} | id=${s.id} | latest=${s.latestIndex}');
          }
        }
      } catch (e) {
        print('ERR  ${src.id}: ${e.toString().split('\n').first}');
      } finally {
        b.dispose();
      }
    }));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
