import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/epub_settings.dart';
import 'package:metruyen_moi/services/epub/epub_auto_resume.dart';
import 'package:metruyen_moi/services/epub/epub_library.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';

final _source = SourceRegistry.all.first.id;
final _now = DateTime(2026, 9, 30, 12);

DownloadedBook _book(
  String id, {
  bool hasPending = false,
  int lastIndex = 100,
  String? source,
}) => DownloadedBook(
  title: id,
  author: '',
  bookId: id,
  source: source ?? _source,
  coverUrl: null,
  done: lastIndex,
  total: lastIndex,
  lastIndex: lastIndex,
  hasPending: hasPending,
  path: '/tmp/$id.epub',
  sizeBytes: 0,
);

Future<Prefs> _prefs({bool enabled = true, DateTime? checkedAt}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await Prefs.load();
  await prefs.saveEpubSettings(EpubSettings(enabled: enabled, path: '/tmp'));
  if (checkedAt != null) await prefs.saveEpubUpdateCheckedAt(checkedAt);
  return prefs;
}

/// Chạy một lượt tự tải trên [books]; trả id các truyện được xếp hàng.
Future<List<String>> _run(
  Prefs prefs,
  List<DownloadedBook> books, {
  Map<String, int> latest = const {},
  List<String>? asked,
}) async {
  final queued = <String>[];
  await EpubAutoResume.custom(
    prefs: prefs,
    latestIndexOf: (b) async {
      asked?.add(b.bookId);
      final n = latest[b.bookId];
      if (n == null) throw Exception('mất mạng');
      return n;
    },
    enqueue: (b) => queued.add(b.bookId),
    scan: (_) async => books,
    now: () => _now,
  ).run();
  return queued;
}

/// Mở app là tải nốt truyện dở + tải chương mới của truyện đã đủ — nhưng dò
/// chương mới có nhịp, kẻo iOS cold-start liên tục dội cả tủ lên máy chủ.
void main() {
  test('tắt "Tự tải EPUB" thì không xếp hàng, không hỏi nguồn', () async {
    final asked = <String>[];
    final queued = await _run(
      await _prefs(enabled: false),
      [_book('dở', hasPending: true), _book('đủ')],
      latest: {'đủ': 200},
      asked: asked,
    );
    expect(queued, isEmpty);
    expect(asked, isEmpty);
  });

  test('truyện dở xếp hàng ngay, không cần hỏi nguồn', () async {
    final asked = <String>[];
    final queued = await _run(await _prefs(checkedAt: _now), [
      _book('dở', hasPending: true),
    ], asked: asked);
    expect(queued, ['dở']);
    expect(asked, isEmpty);
  });

  test('chỉ xếp hàng truyện đủ khi nguồn có chương mới hơn file', () async {
    final prefs = await _prefs();
    final queued = await _run(
      prefs,
      [_book('mới', lastIndex: 100), _book('cũ', lastIndex: 100)],
      latest: {'mới': 101, 'cũ': 100},
    );
    expect(queued, ['mới']);
    expect(prefs.epubUpdateCheckedAt, _now);
  });

  test(
    'nguồn không báo số chương mới nhất thì vẫn xếp hàng để liệt kê lại',
    () async {
      final queued = await _run(
        await _prefs(),
        [_book('lạ')],
        latest: {'lạ': 0},
      );
      expect(queued, ['lạ']);
    },
  );

  test('chưa đủ 6 tiếng từ lần dò trước thì không hỏi lại nguồn', () async {
    final asked = <String>[];
    final queued = await _run(
      await _prefs(checkedAt: _now.subtract(const Duration(hours: 5))),
      [_book('đủ')],
      latest: {'đủ': 200},
      asked: asked,
    );
    expect(asked, isEmpty);
    expect(queued, isEmpty);
  });

  test('đủ 6 tiếng thì dò lại', () async {
    final queued = await _run(
      await _prefs(checkedAt: _now.subtract(EpubAutoResume.updateInterval)),
      [_book('đủ')],
      latest: {'đủ': 200},
    );
    expect(queued, ['đủ']);
  });

  test('mất mạng cả lượt thì không ghi mốc — lần mở sau dò lại ngay', () async {
    final prefs = await _prefs();
    final queued = await _run(prefs, [_book('a'), _book('b')]);
    expect(queued, isEmpty);
    expect(prefs.epubUpdateCheckedAt, isNull);
  });

  test('bỏ qua truyện của nguồn đã gỡ khỏi app', () async {
    final asked = <String>[];
    final queued = await _run(
      await _prefs(),
      [
        _book('dở', hasPending: true, source: 'nguon-da-go'),
        _book('đủ', source: 'nguon-da-go'),
      ],
      latest: {'đủ': 200},
      asked: asked,
    );
    expect(queued, isEmpty);
    expect(asked, isEmpty);
  });
}
