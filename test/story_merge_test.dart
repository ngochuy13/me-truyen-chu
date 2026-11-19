import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/aggregate/story_merge.dart';

import 'support/fake_backend.dart';

/// Các site clone chép chung một kho, nên gom nhiều nguồn vào trang chủ mà
/// không gộp trùng thì màn hình toàn bản sao của cùng một bộ truyện.
void main() {
  Story from(String source, String name, {String author = 'Tác giả A'}) =>
      fakeStory(name, id: '$source-id', author: author).withOrigin(source);

  test('cùng tên + cùng tác giả ở nhiều nguồn -> một thẻ, đếm đủ nguồn', () {
    final merged = StoryMerger().take([
      from('a', 'Đấu Phá Thương Khung'),
      from('b', 'Đấu Phá Thương Khung'),
      from('c', 'Đấu Phá Thương Khung'),
    ]);

    expect(merged, hasLength(1));
    expect(merged.single.sourceCount, 3);
    expect(merged.single.sourceId, 'a', reason: 'bản đầu làm đại diện');
    expect(merged.single.mirrors.map((m) => m.sourceId), [
      'b',
      'c',
    ], reason: 'các bản còn lại thành mirror để trang chi tiết cho chọn nguồn');
  });

  test('khác dấu / khác dấu câu vẫn là một truyện', () {
    final merged = StoryMerger().take([
      from('a', 'Đấu La Đại Lục'),
      from('b', 'dau la dai luc'),
      from('c', 'Đấu La Đại Lục!!!'),
    ]);

    expect(merged, hasLength(1));
    expect(merged.single.sourceCount, 3);
  });

  test('tác giả chưa có dữ liệu thì không được coi là mâu thuẫn', () {
    final merged = StoryMerger().take([
      from('a', 'Phàm Nhân Tu Tiên', author: 'Vong Ngữ'),
      from('b', 'Phàm Nhân Tu Tiên', author: 'Đang cập nhật'),
    ]);

    expect(
      merged,
      hasLength(1),
      reason: 'nguồn cào HTML rất hay bỏ trống ô tác giả',
    );
  });

  test('cùng tên nhưng tác giả khác hẳn -> hai truyện khác nhau', () {
    final merged = StoryMerger().take([
      from('a', 'Trọng Sinh', author: 'Vong Ngữ'),
      from('b', 'Trọng Sinh', author: 'Nhĩ Căn'),
    ]);

    expect(merged, hasLength(2));
    expect(merged.every((s) => s.mirrors.isEmpty), isTrue);
  });

  test('truyện không có tên thì không bao giờ gộp với nhau', () {
    final merged = StoryMerger().take([
      from('a', ''),
      from('b', ''),
      from('c', '???'), // chuẩn hoá xong cũng rỗng
    ]);

    expect(
      merged,
      hasLength(3),
      reason: 'khoá rỗng khớp mọi khoá rỗng -> để lọt là dồn hết thành một thẻ',
    );
  });

  test('truyện đã phát ở lượt trước không quay lại ở lượt sau', () {
    final merger = StoryMerger();
    final first = merger.take([from('a', 'Vũ Thần Chúa Tể')]);
    final second = merger.take([
      from('b', 'Vũ Thần Chúa Tể'), // cùng truyện, nguồn khác -> bỏ
      from('c', 'Thánh Khư'),
    ]);

    expect(first, hasLength(1));
    expect(second.map((s) => s.name), ['Thánh Khư']);
  });

  test('reset (kéo làm mới) thì quên hết những gì đã phát', () {
    final merger = StoryMerger();
    merger.take([from('a', 'Vũ Thần Chúa Tể')]);
    merger.reset();

    expect(merger.take([from('a', 'Vũ Thần Chúa Tể')]), hasLength(1));
  });

  test('bản đại diện được vá ô trống bằng dữ liệu của bản khác', () {
    final thin = Story(
      id: 'a-1',
      name: 'Tru Tiên',
      slug: '',
      synopsis: '',
      author: 'Đang cập nhật',
      statusName: '',
      latestIndex: 0,
      poster: const Poster(),
    ).withOrigin('a');
    final rich = Story(
      id: 'b-1',
      name: 'Tru Tiên',
      slug: '',
      synopsis: 'Tóm tắt đầy đủ',
      author: 'Tiêu Đỉnh',
      statusName: 'Hoàn thành',
      latestIndex: 258,
      poster: const Poster(url: 'https://x/cover.jpg'),
    ).withOrigin('b');

    final merged = StoryMerger().take([thin, rich]).single;

    expect(merged.sourceId, 'a', reason: 'vẫn mở ở nguồn đại diện');
    expect(merged.poster.url, 'https://x/cover.jpg');
    expect(merged.latestIndex, 258);
    expect(merged.synopsis, 'Tóm tắt đầy đủ');
  });

  test('nguồn gốc sống sót qua bước vá dữ liệu chi tiết', () {
    // Trang chi tiết gọi `full.fillGapsFrom(_story)`; bản "full" đến thẳng từ
    // backend nên không mang nguồn gốc. Mất nó là dải chọn nguồn biến mất ngay
    // sau khi trang tải xong.
    final onScreen = StoryMerger().take([
      from('a', 'Tiên Nghịch'),
      from('b', 'Tiên Nghịch'),
    ]).single;
    final fromBackend = fakeStory('Tiên Nghịch', id: 'a-id');

    final patched = fromBackend.fillGapsFrom(onScreen);

    expect(patched.sourceId, 'a');
    expect(patched.sourceCount, 2);
  });

  test('nguồn ưu tiên đứng làm bản đại diện', () {
    // Nguồn đang đăng nhập phải là nguồn mở ra khi bấm vào thẻ — đó là nguồn
    // duy nhất ghi được tiến độ đọc lên máy chủ.
    final merged = StoryMerger(
      preferredSourceId: 'c',
    ).take([from('a', 'Đế Bá'), from('b', 'Đế Bá'), from('c', 'Đế Bá')]).single;

    expect(merged.sourceId, 'c');
    expect(merged.mirrors.map((m) => m.sourceId), ['a', 'b']);
  });

  test('nguồn ưu tiên không có trong nhóm -> giữ bản đầu', () {
    final merged = StoryMerger(
      preferredSourceId: 'zz',
    ).take([from('a', 'Đế Bá'), from('b', 'Đế Bá')]).single;

    expect(merged.sourceId, 'a');
  });

  test('mirror không mang mirror lồng nhau', () {
    final merged = StoryMerger().take([
      from('a', 'Nhất Niệm Vĩnh Hằng'),
      from('b', 'Nhất Niệm Vĩnh Hằng'),
      from('c', 'Nhất Niệm Vĩnh Hằng'),
    ]).single;

    expect(merged.mirrors.every((m) => m.mirrors.isEmpty), isTrue);
  });
}
