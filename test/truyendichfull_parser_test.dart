import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/models/story.dart';

import 'package:metruyen_moi/services/sources/truyendichfull/truyendichfull_mapper.dart';

/// Nguồn REST Node `api.truyendichfull.site` — mapper riêng `TruyenDichFullMapper`
/// (extend `SourceMapper`). Khác các nguồn Madara ở ba chỗ: id là **UUID**, ảnh
/// bìa là **đường dẫn tương đối** (`/uploads/...`, mapper nối host
/// `https://api.truyendichfull.site`), và nội dung chương là **HTML thuần**
/// (`<p>…</p>`, bóc bằng `HtmlText.paragraphs`). Fixture là JSON thật cắt gọn.
void main() {
  const map = TruyenDichFullMapper();

  group('story', () {
    test(
      'dịch JSON đầy đủ — id UUID, bìa tương đối nối host, status chuẩn hoá',
      () {
        final story = map.story({
          'id': '9f3b1c2e-7d4a-4b8c-9e10-abcdef123456',
          'title': 'Bắc Phái Đạo Mộ Bút Ký',
          'description': 'Tóm tắt truyện.',
          'author': 'Tác Giả A',
          'status': 'ONGOING',
          'chapterCount': 1850,
          'updatedAt': '2026-08-01T09:12:51.000Z',
          'createdAt': '2025-04-20T00:00:00.000Z',
          'coverImage': '/uploads/covers/bp.jpg',
          'views': 1200,
          'genres': [
            {'name': 'Tiên Hiệp'},
            'Huyền Huyễn',
            {'name': ''},
          ],
        });

        expect(story.id, '9f3b1c2e-7d4a-4b8c-9e10-abcdef123456');
        expect(story.name, 'Bắc Phái Đạo Mộ Bút Ký');
        // Nguồn định danh bằng id, không dùng slug.
        expect(story.slug, isEmpty);
        expect(story.synopsis, 'Tóm tắt truyện.');
        expect(story.author, 'Tác Giả A');
        expect(story.statusName, 'Đang ra');
        expect(story.latestIndex, 1850);
        expect(story.chapterCount, 1850);
        expect(story.viewCount, 1200);
        // Đường dẫn tương đối -> nối host CDN.
        expect(
          story.poster.url,
          'https://api.truyendichfull.site/uploads/covers/bp.jpg',
        );
        // Genres lọc mục tên rỗng và chấp cả object lẫn chuỗi.
        expect(story.genres, ['Tiên Hiệp', 'Huyền Huyễn']);
        expect(story.newChapAt, DateTime.parse('2026-08-01T09:12:51.000Z'));
        expect(story.publishedAt, DateTime.parse('2025-04-20T00:00:00.000Z'));
      },
    );

    test('COMPLETED -> Hoàn thành; bìa tuyệt đối giữ nguyên', () {
      final story = map.story({
        'id': '1',
        'title': 'X',
        'status': 'COMPLETED',
        'coverImage': 'https://cdn.example.com/x.jpg',
      });
      expect(story.statusName, 'Hoàn thành');
      expect(story.poster.url, 'https://cdn.example.com/x.jpg');
    });

    test('author thiếu -> mặc định "Đang cập nhật"; status lạ -> rỗng', () {
      final story = map.story({
        'id': '2',
        'title': 'Y',
        'status': 'WEIRD',
        'coverImage': '',
      });
      expect(story.author, 'Đang cập nhật');
      expect(story.statusName, isEmpty);
      expect(story.poster.url, isNull);
    });
  });

  group('category', () {
    test('dịch thể loại với storyCount', () {
      final category = map.category({
        'id': 'cat-1',
        'name': 'Tiên Hiệp',
        'slug': 'tien-hiep',
        'storyCount': 320,
      });
      expect(category.id, 'cat-1');
      expect(category.name, 'Tiên Hiệp');
      expect(category.slug, 'tien-hiep');
      expect(category.totalBooks, 320);
    });
  });

  group('chapter', () {
    test('dịch chương — order -> index, locked -> isLocked', () {
      final chapter = map.chapter({
        'id': 'chap-10',
        'title': 'Chương 10: Cái kết',
        'order': 10,
        'views': 55,
        'locked': true,
      });
      expect(chapter.id, 'chap-10');
      expect(chapter.name, 'Chương 10: Cái kết');
      expect(chapter.index, 10);
      expect(chapter.viewCount, 55);
      expect(chapter.isLocked, isTrue);
    });

    test('chapterNav bóc id/number/isLocked', () {
      final nav = map.chapterNav({'id': 'chap-3', 'order': 3, 'locked': false});
      expect(nav.id, 'chap-3');
      expect(nav.number, 3);
      expect(nav.isLocked, isFalse);
    });
  });

  group('chapterContent', () {
    test('bóc HTML thuần thành các đoạn văn', () {
      final cc = map.chapterContent({
        'id': 'chap-5',
        'storyId': 'book-1',
        'title': 'Chương 5: Gặp gỡ',
        'order': 5,
        'content':
            '<p>Đoạn văn một về kiếm tu.</p><p>Đoạn văn hai của chương.</p>',
        'locked': false,
      }, fallbackId: 'x');

      expect(cc.id, 'chap-5');
      expect(cc.bookId, 'book-1');
      expect(cc.name, 'Chương 5: Gặp gỡ');
      expect(cc.index, 5);
      expect(cc.paragraphs, [
        'Đoạn văn một về kiếm tu.',
        'Đoạn văn hai của chương.',
      ]);
      expect(cc.isLocked, isFalse);
    });

    test('không có id -> dùng fallbackId; chương khoá đánh dấu isLocked', () {
      final cc = map.chapterContent({
        'storyId': 'book-2',
        'title': 'Chương VIP',
        'order': 1,
        'content': '<p>Nội dung mở khoá.</p>',
        'locked': true,
      }, fallbackId: 'chap-vip');
      expect(cc.id, 'chap-vip');
      expect(cc.isLocked, isTrue);
    });
  });

  group('user & reading', () {
    test('user dùng username hoặc name', () {
      final u1 = map.user({'id': 'u1', 'username': 'tacgia', 'email': 'a@b.c'});
      expect(u1.name, 'tacgia');
      final u2 = map.user({'id': 'u2', 'name': 'Tác Giả', 'email': 'd@e.f'});
      expect(u2.name, 'Tác Giả');
    });

    test('reading gắn book khi có story, không thì Story.unknown', () {
      final reading = map.reading({
        'storyId': 'book-1',
        'chapterId': 'chap-2',
        'order': 2,
        'updatedAt': '2026-07-01T10:00:00.000Z',
        'story': {'id': 'book-1', 'title': 'Tên Truyện'},
      });
      expect(reading.bookId, 'book-1');
      expect(reading.chapterId, 'chap-2');
      expect(reading.chapterIndex, 2);
      // Không có story -> Story.unknown.
      final bare = map.reading({
        'storyId': 'book-9',
        'chapterId': 'chap-9',
        'order': 1,
      });
      expect(bare.book, Story.unknown);
    });
  });
}
