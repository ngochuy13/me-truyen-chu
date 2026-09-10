import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/category.dart';
import 'package:metruyen_moi/services/aggregate/source_filter.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';

import 'support/fake_backend.dart';

/// Gom nhiều nguồn thì bộ lọc phải được **dịch** sang từng nguồn. Đưa thẳng id
/// thể loại của nguồn này sang nguồn kia là ra danh sách sai mà không báo lỗi —
/// nguồn nào không lọc đúng được thì phải bị loại khỏi lượt gom, không lặng lẽ
/// trả về danh sách chưa lọc.
void main() {
  const resolver = SourceFilterResolver();

  MeTruyenApi apiWith({
    SourceCapabilities capabilities = const SourceCapabilities(),
    List<Category> categories = const [],
  }) {
    final api = MeTruyenApi(
      source: fakeSource(
        id: 'src',
        capabilities: capabilities,
        build: () => FakeBackend(onCategories: () async => categories),
      ),
    );
    addTearDown(api.dispose);
    return api;
  }

  test('không lọc gì -> mọi nguồn đều tham gia', () async {
    final resolved = await resolver.resolve(apiWith(), const StoryFilter());

    expect(resolved, isNotNull);
  });

  test('nguồn không làm được kiểu sắp xếp đang chọn -> bị loại', () async {
    final api = apiWith(
      capabilities: const SourceCapabilities(sorts: [SortOption.latest]),
    );

    final resolved = await resolver.resolve(
      api,
      const StoryFilter(sort: SortOption.topRated),
    );

    expect(resolved, isNull);
  });

  test('nguồn không lọc được giới -> bị loại thay vì trả bừa', () async {
    final api = apiWith(
      capabilities: const SourceCapabilities(genderFilter: false),
    );

    final resolved = await resolver.resolve(
      api,
      const StoryFilter(sex: SexFilter.female),
    );

    expect(
      resolved,
      isNull,
      reason: 'chọn "Truyện nữ" mà trộn vào truyện nam là bộ lọc hỏng',
    );
  });

  test('thể loại khớp theo TÊN, trả về id của chính nguồn đó', () async {
    final api = apiWith(
      categories: const [
        Category(id: 'src-99', name: 'Tiên Hiệp', slug: 'tien-hiep'),
      ],
    );

    final resolved = await resolver.resolve(
      api,
      const StoryFilter(
        category: Category(id: 'other-1', name: 'tiên hiệp', slug: ''),
      ),
    );

    expect(resolved, isNotNull);
    expect(
      resolved!.category.id,
      'src-99',
      reason: 'id là của riêng từng nguồn, chỉ có tên là so được',
    );
  });

  test('nguồn không có thể loại tương ứng -> bị loại', () async {
    final api = apiWith(
      categories: const [Category(id: 'src-1', name: 'Đô Thị', slug: '')],
    );

    final resolved = await resolver.resolve(
      api,
      const StoryFilter(
        category: Category(id: 'other-1', name: 'Tiên Hiệp', slug: ''),
      ),
    );

    expect(resolved, isNull);
  });

  test('không lấy được danh mục -> bỏ nguồn, không đoán bừa', () async {
    final api = MeTruyenApi(
      source: fakeSource(
        id: 'broken',
        build: () => FakeBackend(
          onCategories: () async => throw const ApiException('lỗi mạng'),
        ),
      ),
    );
    addTearDown(api.dispose);

    final resolved = await resolver.resolve(
      api,
      const StoryFilter(
        category: Category(id: 'other-1', name: 'Tiên Hiệp', slug: ''),
      ),
    );

    expect(resolved, isNull);
  });
}
