import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_progress.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';

const _layout = 'noto-serif|19.0|1.75|390.0';

ReadingSpot _spot(double offset, {String layout = _layout}) =>
    ReadingSpot(offset: offset, ratio: 0.5, layout: layout);

/// Chỗ đọc dở phải sống sót qua lần mở app sau, và không lẫn giữa các
/// chương / các nguồn.
void main() {
  late Prefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  test('lưu rồi đọc lại đúng chỗ của từng chương', () async {
    await prefs.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
      spot: _spot(1234.5),
    );
    await prefs.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c2',
      spot: _spot(99),
    );

    final c1 = prefs.progress.spot(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
    );
    expect(c1?.offset, closeTo(1234.5, 0.1));
    expect(c1?.layout, _layout);
    expect(
      prefs.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c2')
          ?.offset,
      closeTo(99, 0.1),
    );
  });

  test('chương chưa đọc -> null', () {
    expect(
      prefs.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'x'),
      isNull,
    );
  });

  test('ghi đè khi đọc tiếp cùng chương', () async {
    for (final offset in [10.0, 500.0, 750.0]) {
      await prefs.progress.save(
        kMetruyenChuSource,
        bookId: 'b1',
        chapterId: 'c1',
        spot: _spot(offset),
      );
    }

    expect(
      prefs.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(750, 0.1),
    );
  });

  test('id trùng nhau ở hai nguồn không đè lên nhau', () async {
    await prefs.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
      spot: _spot(300),
    );
    await prefs.progress.save(
      kMetruyenCvSource,
      bookId: 'b1',
      chapterId: 'c1',
      spot: _spot(800),
    );

    expect(
      prefs.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(300, 0.1),
    );
    expect(
      prefs.progress
          .spot(kMetruyenCvSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(800, 0.1),
    );
  });

  test('đổi bố cục thì offset cũ hết dùng được', () async {
    await prefs.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
      spot: _spot(1000),
    );
    final saved = prefs.progress.spot(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
    )!;

    expect(saved.fits(_layout), isTrue);
    expect(
      saved.fits('noto-serif|24.0|1.75|390.0'),
      isFalse,
      reason: 'đổi cỡ chữ',
    );
    expect(saved.fits('lora|19.0|1.75|390.0'), isFalse, reason: 'đổi font');
    expect(
      saved.fits('noto-serif|19.0|2.0|390.0'),
      isFalse,
      reason: 'đổi giãn dòng',
    );
    expect(
      saved.fits('noto-serif|19.0|1.75|820.0'),
      isFalse,
      reason: 'xoay ngang',
    );
  });

  test('đọc nhiều chương thì cắt bớt chương cũ, giữ chương mới nhất', () async {
    // Vượt hạn mức (400) để kích hoạt cắt bớt.
    for (var i = 0; i < 430; i++) {
      await prefs.progress.save(
        kMetruyenChuSource,
        bookId: 'b1',
        chapterId: 'c$i',
        spot: _spot(100),
      );
    }

    expect(
      prefs.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c429'),
      isNotNull,
      reason: 'chương vừa đọc phải còn',
    );
    expect(
      prefs.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c0'),
      isNull,
      reason: 'chương cũ nhất bị cắt',
    );
  });

  test('dữ liệu hỏng không làm sập trình đọc', () async {
    SharedPreferences.setMockInitialValues({
      'reader_progress_${kMetruyenChuSource.id}': '{khong-phai-json',
    });
    final fresh = await Prefs.load();

    expect(
      fresh.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1'),
      isNull,
    );
    await fresh.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c1',
      spot: _spot(640),
    );
    expect(
      fresh.progress
          .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1')
          ?.offset,
      closeTo(640, 0.1),
    );
  });
}
