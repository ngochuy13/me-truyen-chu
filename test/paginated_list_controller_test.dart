import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/widgets/paginated_list_controller.dart';
import 'package:metruyen_moi/services/api_types.dart';

class _Item {
  final int id;
  const _Item(this.id);
}

void main() {
  test('loadMore appends page và bump page', () async {
    final calls = <int>[];
    final c = PaginatedListController<int>(
      loadPage: (p) async {
        calls.add(p);
        return [p * 10, p * 10 + 1];
      },
    );
    await c.loadMore();
    expect(c.page, 2);
    expect(c.items, [10, 11]);
    await c.loadMore();
    expect(c.items, [10, 11, 20, 21]);
    expect(c.loading, isFalse);
    c.dispose();
  });

  test(
    'guard in-flight: gọi lại lúc đang load không chạy loader lần nữa',
    () async {
      final gate = Completer<List<int>>();
      var calls = 0;
      final c = PaginatedListController<int>(
        loadPage: (p) {
          calls++;
          return gate.future;
        },
      );
      final first = c.loadMore();
      // Đang loading — loadMore thứ 2 bị chặn.
      await c.loadMore();
      expect(calls, 1);
      expect(c.loading, isTrue);
      gate.complete([1, 2]);
      await first;
      expect(c.loading, isFalse);
      expect(c.items, [1, 2]);
      c.dispose();
    },
  );

  test('dedup theo id loại bỏ trùng khi API lặp trang', () async {
    final c = PaginatedListController<_Item>(
      loadPage: (p) async =>
          p == 1 ? const [_Item(1), _Item(2)] : const [_Item(2), _Item(3)],
      idOf: (x) => x.id,
    );
    await c.loadMore();
    await c.loadMore();
    expect(c.items.map((x) => x.id), [1, 2, 3]);
    c.dispose();
  });

  test('hasMore=false khi trang trả rỗng', () async {
    final c = PaginatedListController<int>(loadPage: (p) async => []);
    await c.loadMore();
    expect(c.items, isEmpty);
    expect(c.hasMore, isFalse);
    expect(c.loading, isFalse);
    c.dispose();
  });

  test('reset: xoá list, về trang 1, bump thế hệ', () async {
    final c = PaginatedListController<int>(loadPage: (p) async => [1]);
    await c.loadMore();
    c.reset();
    expect(c.items, isEmpty);
    expect(c.page, 1);
    expect(c.hasMore, isTrue);
    await c.loadMore();
    expect(c.items, [1]);
    expect(c.page, 2);
    c.dispose();
  });

  test('thế hệ: kết quả request cũ bị bỏ sau reset', () async {
    final gate = Completer<List<int>>();
    final c = PaginatedListController<int>(
      loadPage: (p) async {
        if (p == 1) return gate.future;
        return [99];
      },
    );
    final pending = c.loadMore();
    c.reset(); // bump thế hệ — request cũ hết hạn
    gate.complete([1, 2]);
    await pending;
    expect(c.items, isEmpty); // kết quả cũ bị bỏ
    c.dispose();
  });

  test('lỗi ApiException đặt error và nhả loading', () async {
    final c = PaginatedListController<int>(
      loadPage: (p) async => throw const ApiException('mạng lỗi'),
    );
    await c.loadMore();
    expect(c.error, 'mạng lỗi');
    expect(c.loading, isFalse);
    c.dispose();
  });

  test('primeFromCache gán trang-2 tương đương và giữ hasMore', () async {
    final c = PaginatedListController<int>(loadPage: (p) async => []);
    c.primeFromCache([1, 2, 3]);
    expect(c.page, 2);
    expect(c.hasMore, isTrue);
    expect(c.items, [1, 2, 3]);
    c.dispose();
  });

  test(
    'replaceFirstPage thay items bằng trang-1, page=2, giữ hasMore',
    () async {
      final c = PaginatedListController<int>(loadPage: (p) async => [7, 8]);
      await c.loadMore(); // items = [7,8], page=2
      await c.replaceFirstPage();
      expect(c.items, [7, 8]);
      expect(c.page, 2);
      expect(c.hasMore, isTrue);
      c.dispose();
    },
  );

  test('onPageLoaded chạy sau khi đổ trang với số trang 1-based', () async {
    final seen = <int>[];
    final c = PaginatedListController<int>(
      loadPage: (p) async => [p],
      onPageLoaded: (page, list) => seen.add(page),
    );
    await c.loadMore();
    await c.loadMore();
    expect(seen, [1, 2]);
    c.dispose();
  });
}
