import 'package:flutter_test/flutter_test.dart';

import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_mapper.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_parser.dart';
import 'package:metruyen_moi/services/sources/truyendocviet/truyendocviet_site.dart';

/// Nguồn lai JSON API + SSR nhúng `window.__INITIAL_DATA__`. Các fixture dưới là
/// dữ liệu thật cắt từ `truyendocviet.shop` `2026-08-17` — chỉ bỏ bớt trường
/// thừa. Site đổi cấu trúc là mấy ca này đỏ trước.
void main() {
  const parser = TruyenDocVietParser();
  final map = TruyenDocVietMapper(baseUrl: kTruyenDocVietSite.baseUrl);

  group('extractInitialData', () {
    test('bóc JSON từ trang SSR', () {
      const html = '''
<html><head></head><body>
<script>window.__INITIAL_DATA__ = {"Categories":[{"_id":432,"CategoryName":"Thể loại truyện","Alias":"the-loai-truyen"}],"Page":1}</script>
</body></html>
''';
      final data = parser.extractInitialData(html);
      expect((data['Categories'] as List).length, 1);
      expect(data['Page'], 1);
    });

    test('trang không có dữ liệu -> rỗng, không ném', () {
      expect(parser.extractInitialData('<html>hello</html>'), isEmpty);
    });

    /// Có `</script>` đóng ngay sau JSON là đủ; JSON không chứa chuỗi đó nên
    /// regex neo vào điểm đóng là đúng.
    test('JSON chứa chuỗi có < vẫn bóc trọn', () {
      const html = '''
<script>window.__INITIAL_DATA__ = {"PageData":{"chapterInfo":{"Description":"Đoạn 1\\n <b>Đoạn 2</b>"}}}</script>
''';
      final data = parser.extractInitialData(html);
      final ci = (data['PageData'] as Map)['chapterInfo'] as Map;
      expect(ci['Description'], 'Đoạn 1\n <b>Đoạn 2</b>');
    });
  });

  group('sách', () {
    test('booksFromResults chuẩn hoá object từ JSON API', () {
      final books = parser.booksFromResults([
        {
          '_id': '4740',
          'SeoUrl': 'bac-phai-dao-mo-but-ky',
          'ContentTitle': 'Bắc Phái Đạo Mộ Bút Ký',
          'Recap': 'Tóm tắt truyện',
          'Note2': 'NOT_FULL',
          'ChapterCount': 1850,
          'Thumbnail': '/uploads/books/x.jpg',
          'ModifiedDate': '2026-07-16T09:12:51.336Z',
          'ListAuthors': [
            {'_id': '1', 'ContentTitle': 'Tác Giả A', 'SeoUrl': 'tac-gia-a'},
          ],
        },
      ]);
      expect(books, hasLength(1));
      final story = map.story(books.first);
      expect(story.id, 'bac-phai-dao-mo-but-ky');
      expect(story.slug, 'bac-phai-dao-mo-but-ky');
      expect(story.name, 'Bắc Phái Đạo Mộ Bút Ký');
      expect(story.author, 'Tác Giả A');
      expect(story.authorId, 'tac-gia-a');
      expect(story.statusName, 'Đang ra');
      expect(story.latestIndex, 1850);
      // Bìa tương đối -> gắn gốc site.
      expect(
        story.poster.url,
        'https://truyendocviet.shop/uploads/books/x.jpg',
      );
      expect(story.newChapAt, isNotNull);
    });

    test('booksFromResults giữ cờ VIP của truyện', () {
      final books = parser.booksFromResults([
        {
          '_id': '4740',
          'SeoUrl': 'vip-truyen',
          'ContentTitle': 'Truyện VIP',
          'IsVip': true,
        },
        {
          '_id': '4741',
          'SeoUrl': 'thuong-truyen',
          'ContentTitle': 'Truyện thường',
          'IsVip': false,
        },
      ]);
      final stories = books.map(map.story).toList();
      expect(stories[0].isVip, isTrue);
      expect(stories[1].isVip, isFalse);
    });

    test('detailBook giữ cờ VIP từ CurrentBook', () {
      final initial = {
        'CurrentBook': {
          '_id': '4740',
          'SeoUrl': 'vip-truyen',
          'ContentTitle': 'Truyện VIP',
          'IsVip': true,
        },
      };
      expect(map.story(parser.detailBook(initial)).isVip, isTrue);
    });

    test('detailBook lấy thống kê + thể loại từ PageData/Categories', () {
      final initial = {
        'CurrentBook': {
          '_id': '4740',
          'SeoUrl': 'bac-phai-dao-mo-but-ky',
          'ContentTitle': 'Bắc Phái Đạo Mộ Bút Ký',
          'Note2': 'FULL',
          'ChapterCount': 1850,
          'Thumbnail': '/uploads/books/x.jpg',
          'SubCategories': [437, 474],
        },
        'PageData': {'totalViews': 1392, 'totalFollows': 7},
        'Categories': [
          {'_id': 437, 'CategoryName': 'Cung đấu'},
          {'_id': 474, 'CategoryName': 'Xuyên không'},
          {'_id': 432, 'CategoryName': 'Thể loại truyện'},
        ],
      };
      final story = map.story(parser.detailBook(initial));
      expect(story.statusName, 'Hoàn thành');
      expect(story.viewCount, 1392);
      expect(story.bookmarkCount, 7);
      expect(story.genres, ['Cung đấu', 'Xuyên không']);
      expect(parser.bookNumericId(initial), '4740');
    });
  });

  group('thể loại', () {
    test('categories lọc mục rỗng tên', () {
      final cats = parser.categories({
        'Categories': [
          {'_id': 1, 'CategoryName': '', 'Alias': ''},
          {'_id': 437, 'CategoryName': 'Cung đấu', 'Alias': 'cung-dau'},
        ],
      });
      expect(map.categories(cats).single.id, '437');
    });
  });

  group('tác giả', () {
    test('authorBooks bóc PageData.arrAuthorBooks', () {
      final books = parser.authorBooks({
        'PageData': {
          'arrAuthorBooks': [
            {
              '_id': '3313',
              'SeoUrl':
                  'nghe-hieu-chuyen-thu-cung-nha-ta-bien-thanh-vuon-bach-thu',
              'ContentTitle': 'Nghe Hiểu Chuyện Thú Cưng',
              'Note2': 'NOT_FULL',
              'Thumbnail': '/uploads/a.jpg',
              'ListAuthors': [
                {
                  '_id': '1',
                  'ContentTitle': 'Đế Cửu Thiên',
                  'SeoUrl': 'de-cuu-thien',
                },
              ],
            },
          ],
        },
      });
      final story = map.story(books.single);
      expect(
        story.slug,
        'nghe-hieu-chuyen-thu-cung-nha-ta-bien-thanh-vuon-bach-thu',
      );
      expect(story.authorId, 'de-cuu-thien');
    });
  });

  group('chương', () {
    test('chapters tạo id `{slug}/{chapterId}` và chỉ mục từ ContentOrder', () {
      final items = parser.chapters([
        {
          '_id': '4277424',
          'ContentTitle': 'Chương 1: Rời nhà',
          'ContentOrder': 1,
        },
        {
          '_id': '4277425',
          'ContentTitle': 'Chương 2: Bán hàng',
          'ContentOrder': 2,
        },
      ], slug: 'bac-phai-dao-mo-but-ky');
      final chaps = map.chapters(items);
      expect(chaps.first.id, 'bac-phai-dao-mo-but-ky/4277424');
      expect(chaps.first.index, 1);
      expect(chaps[1].id, 'bac-phai-dao-mo-but-ky/4277425');
    });

    test('chapterContent tách đoạn văn và nối chương trước/sau', () {
      final initial = {
        'PageData': {
          'chapterInfo': {
            '_id': '4277424',
            'ContentTitle': 'Chương 1: Rời nhà',
            'ContentOrder': 1,
            'Description':
                'Ta ở trong đó suốt bảy năm.\nNgày đầu tiên ra tù.\n',
          },
          'prevChapterInfo': null,
          'nextChapterInfo': {'_id': '4277425', 'ContentOrder': 2},
        },
      };
      final cc = map.chapterContent(
        parser.chapterContent(initial, slug: 'bac-phai-dao-mo-but-ky'),
        fallbackId: 'x',
      );
      expect(cc.bookId, 'bac-phai-dao-mo-but-ky');
      expect(cc.index, 1);
      expect(cc.paragraphs, [
        'Ta ở trong đó suốt bảy năm.',
        'Ngày đầu tiên ra tù.',
      ]);
      expect(cc.prevId, isNull);
      expect(cc.nextId, 'bac-phai-dao-mo-but-ky/4277425');
      expect(cc.isLocked, isFalse);
    });

    test('chapter VIP (khoá) đánh dấu isLocked', () {
      final initial = {
        'PageData': {
          'chapterInfo': {
            '_id': '1234107',
            'ContentTitle': 'Chương 101: Khảo thí',
            'ContentOrder': 101,
            'IsVip': true,
            'Description':
                'Vui lòng đăng nhập để đọc tiếp nội dung chương này.',
          },
        },
      };
      final cc = map.chapterContent(
        parser.chapterContent(initial, slug: 'tinh-lo-tien-tung'),
        fallbackId: 'x',
      );
      expect(cc.isLocked, isTrue);
      // Lời mời đăng nhập không phải nội dung -> reader hiện màn hình khoá.
      expect(cc.paragraphs, isEmpty);
    });
  });
}
