import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/pages/detail/other_sources_controller.dart';
import 'package:metruyen_moi/pages/detail/other_sources_section.dart';
import 'package:metruyen_moi/services/aggregate/cross_source_search.dart';
import 'package:metruyen_moi/services/aggregate/source_api_pool.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/theme/app_theme.dart';

import 'support/fake_backend.dart';

const _name = 'Nhân Cách Của Ta Siêu Hội Diễn 【 Thẻ Bài Đóng Vai 】';

Story _story(String name, {String author = 'Yên Hỏa Miêu Miêu', int ch = 0}) =>
    Story(
      id: name,
      name: name,
      slug: '',
      synopsis: '',
      author: author,
      statusName: '',
      latestIndex: ch,
      poster: const Poster(),
    );

/// Nguồn giả: ô tìm trả [results]; [calls] đếm số lần bị gọi.
class _Src {
  _Src(this.id, this.results, {this.search = true, this.fail = false});
  final String id;
  final List<Story> results;
  final bool search;
  final bool fail;
  final List<String> calls = [];

  late final NovelSource source = fakeSource(
    id: id,
    capabilities: SourceCapabilities(search: search),
    build: () => FakeBackend(
      onSearch: (keyword, page) async {
        calls.add(keyword);
        if (fail) throw const ApiException('site chết');
        return results;
      },
    ),
  );
}

Future<SourceApiPool> _pool() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await Prefs.load();
  return SourceApiPool(
    prefs: prefs,
    primary: MeTruyenApi(source: fakeSource(id: 'primary')),
  );
}

void main() {
  group('so khớp cùng truyện', () {
    test('tên lõi bỏ đuôi trong mọi kiểu ngoặc', () {
      expect(coreTitle(_name), 'Nhân Cách Của Ta Siêu Hội Diễn');
      expect(coreTitle('Tru Tiên (Bản Dịch) [Full]'), 'Tru Tiên');
      expect(coreTitle('【Toàn bộ trong ngoặc】'), '【Toàn bộ trong ngoặc】');
    });

    test('khớp khi khác đuôi ngoặc / khác dấu, tác giả không mâu thuẫn', () {
      final here = _story(_name);
      expect(
        isSameStory(here, _story('nhan cach cua ta sieu hoi dien')),
        isTrue,
      );
      expect(isSameStory(here, _story(_name, author: '')), isTrue);
    });

    test('không khớp khi tác giả mâu thuẫn hoặc tên khác', () {
      final here = _story(_name);
      expect(isSameStory(here, _story(_name, author: 'Người Khác')), isFalse);
      expect(isSameStory(here, _story('Nhân Cách Của Ta')), isFalse);
      expect(isSameStory(_story('!!!'), _story('???')), isFalse);
    });
  });

  group('CrossSourceSearch', () {
    setUp(() => CrossSourceSearch.forget(_story(_name)));

    test('lấy bản khớp ở từng nguồn, bỏ qua nguồn lỗi / không tìm được / '
        'nguồn đang xem', () async {
      final hit = _Src('a', [_story('Khác hẳn'), _story(_name, ch: 120)]);
      final miss = _Src('b', [_story('Khác hẳn')]);
      final dead = _Src('c', const [], fail: true);
      final noSearch = _Src('d', [_story(_name)], search: false);
      final current = _Src('e', [_story(_name)]);
      final search = CrossSourceSearch(pool: await _pool(), concurrency: 2);

      final steps = await search
          .find(
            _story(_name),
            sources: [
              hit,
              miss,
              dead,
              noSearch,
              current,
            ].map((s) => s.source).toList(),
            skipSourceIds: {'e'},
          )
          .toList();

      final last = steps.last;
      expect(last.finished, isTrue);
      expect(last.total, 3);
      expect(last.found.single.sourceId, 'a');
      expect(last.found.single.latestIndex, 120);
      expect(
        hit.calls.single,
        'Nhân Cách Của Ta Siêu Hội Diễn',
        reason: 'tìm bằng tên lõi',
      );
      expect(noSearch.calls, isEmpty);
      expect(current.calls, isEmpty);
      expect(steps.first.done, 0, reason: 'báo ngay có bao nhiêu nguồn sẽ dò');
    });

    test('mở lại trong phiên: dùng nhớ đệm, không gọi mạng lần hai', () async {
      final hit = _Src('a', [_story(_name)]);
      final search = CrossSourceSearch(pool: await _pool());
      await search.find(_story(_name), sources: [hit.source]).toList();
      final again = await search
          .find(_story(_name), sources: [hit.source])
          .toList();

      expect(hit.calls, hasLength(1));
      expect(again.single.found.single.sourceId, 'a');
    });
  });

  testWidgets('block Nguồn truyện: nguồn đang xem + nguồn dò được kèm "+N"', (
    tester,
  ) async {
    CrossSourceSearch.forget(_story(_name));
    final pool = await tester.runAsync(_pool);
    final more = _Src('nhieu', [_story(_name, ch: 150)]);
    final less = _Src('it', [_story(_name, ch: 80)]);
    final picked = <Story>[];
    final controller = OtherSourcesController(
      story: _story(_name, ch: 100),
      currentSourceId: 'dang-xem',
      search: CrossSourceSearch(pool: pool!),
      sources: [less.source, more.source],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: OtherSourcesSection(
            controller: controller,
            currentChapters: 100,
            onPick: picked.add,
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      controller.start();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('Đang xem'), findsOneWidget);
    expect(find.text('Có ở 2 nguồn khác'), findsOneWidget);
    expect(find.text('150 chương'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
    expect(
      find.textContaining('+'),
      findsOneWidget,
      reason: 'nguồn ít chương hơn không gắn nhãn',
    );
    // Nguồn nhiều chương hơn đứng trước.
    expect(
      tester.getTopLeft(find.text('150 chương')).dx,
      lessThan(tester.getTopLeft(find.text('80 chương')).dx),
    );

    await tester.tap(find.text('150 chương'));
    expect(picked.single.sourceId, 'nhieu');
  });
}
