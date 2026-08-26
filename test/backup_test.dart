import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/story.dart';
import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/backup.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_progress.dart';
import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_backend.dart';
import 'package:metruyen_moi/services/sources/truyendichfull/truyendichfull_backend.dart';

Story _book(String id, {String name = 'Truyện', int chapters = 100}) => Story(
  id: id,
  name: name,
  slug: '',
  synopsis: '',
  author: 'Ai đó',
  statusName: 'Đang ra',
  latestIndex: chapters,
  chapterCount: chapters,
  poster: const Poster(url: 'https://x/cover.jpg'),
);

const _layout = 'noto-serif|19.0|1.75|390.0';

ReadingSpot _spot(double offset) =>
    ReadingSpot(offset: offset, ratio: 0.5, layout: _layout);

/// Dựng một "máy" mới với prefs trắng và trả về Prefs của nó.
Future<Prefs> _freshDevice() async {
  SharedPreferences.setMockInitialValues({});
  return Prefs.load();
}

/// Sao lưu bằng file JSON là đường đồng bộ không cần máy chủ, nên hai điều phải
/// đúng tuyệt đối: nhập **không được làm mất** gì đang có, và nhập đi nhập lại
/// phải cho cùng kết quả.
void main() {
  test(
    'xuất rồi nhập ở máy trắng -> dựng lại đủ tủ truyện và chỗ đọc dở',
    () async {
      final a = await _freshDevice();
      await a.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1', name: 'Kiếm Đế', chapters: 200),
        chapterId: 'c30',
        chapterIndex: 30,
      );
      await a.localReadings.record(
        kTruyenDichFullSource,
        book: _book('b9', name: 'Phàm Nhân'),
        chapterId: 'c2',
        chapterIndex: 2,
      );
      await a.progress.save(
        kMetruyenChuSource,
        bookId: 'b1',
        chapterId: 'c30',
        spot: _spot(1234.5),
      );
      final json = BackupService(a).exportJson();

      final b = await _freshDevice();
      expect(b.localReadings.all(), isEmpty);
      final report = await BackupService(b).import(BackupService.decode(json));

      expect(report.readings, 2);
      expect(report.chapters, 1);
      expect(report.settingsRestored, isFalse);
      expect(b.localReadings.all(), hasLength(2));
      expect(
        b.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        30,
      );
      // Bìa/tên đi kèm trong file -> máy đích dựng lại tủ truyện không cần mạng.
      expect(
        b.localReadings.progress(kMetruyenChuSource, 'b1')?.book.name,
        'Kiếm Đế',
      );
      expect(b.localReadings.list(kTruyenDichFullSource), hasLength(1));
      expect(
        b.progress
            .spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c30')
            ?.offset,
        1234.5,
      );
    },
  );

  test(
    'nhập là trộn: chương đọc xa hơn ở máy đích không bị file cũ kéo lùi',
    () async {
      // Máy A đọc tới chương 5 rồi xuất.
      final a = await _freshDevice();
      await a.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c5',
        chapterIndex: 5,
      );
      final oldBackup = BackupService(a).exportJson();

      // Máy B đã đọc tới chương 50 — mới hơn.
      final b = await _freshDevice();
      await b.localReadings.record(
        kMetruyenChuSource,
        book: _book('b1'),
        chapterId: 'c50',
        chapterIndex: 50,
      );

      final report = await BackupService(
        b,
      ).import(BackupService.decode(oldBackup));

      expect(report.readings, 0, reason: 'file cũ hơn -> không đổi gì');
      expect(report.isEmpty, isTrue);
      expect(
        b.localReadings.progress(kMetruyenChuSource, 'b1')?.chapterIndex,
        50,
      );
    },
  );

  test('nhập hai lần cùng một file -> lần hai không đổi gì', () async {
    final a = await _freshDevice();
    await a.localReadings.record(
      kMetruyenChuSource,
      book: _book('b1'),
      chapterId: 'c5',
      chapterIndex: 5,
    );
    await a.progress.save(
      kMetruyenChuSource,
      bookId: 'b1',
      chapterId: 'c5',
      spot: _spot(100),
    );
    final json = BackupService(a).exportJson();

    final b = await _freshDevice();
    final first = await BackupService(b).import(BackupService.decode(json));
    final second = await BackupService(b).import(BackupService.decode(json));

    expect(first.isEmpty, isFalse);
    expect(second.isEmpty, isTrue);
    expect(b.localReadings.all(), hasLength(1));
  });

  test('cài đặt chỉ được đè khi có yêu cầu', () async {
    final a = await _freshDevice();
    await a.saveReaderSettings(
      a.readerSettings.copyWith(fontSize: 30, themeId: 'dark'),
    );
    await a.addSearchHistory('tiên nghịch');
    final json = BackupService(a).exportJson();

    final noRestore = await _freshDevice();
    final before = noRestore.readerSettings.fontSize;
    await BackupService(noRestore).import(BackupService.decode(json));
    expect(noRestore.readerSettings.fontSize, before);
    expect(noRestore.searchHistory, isEmpty);

    final restore = await _freshDevice();
    final report = await BackupService(
      restore,
    ).import(BackupService.decode(json), restoreSettings: true);
    expect(report.settingsRestored, isTrue);
    expect(restore.readerSettings.fontSize, 30);
    expect(restore.readerSettings.themeId, 'dark');
    expect(restore.searchHistory, ['tiên nghịch']);
  });

  test('file sao lưu không chứa token đăng nhập', () async {
    final prefs = await _freshDevice();
    await prefs.saveSession(
      kMetruyenChuSource,
      const Session(
        token: 'SUPER_SECRET_TOKEN',
        refreshToken: 'SECRET_REFRESH',
        userId: 'u1',
      ),
    );
    final json = BackupService(prefs).exportJson();
    expect(json, isNot(contains('SUPER_SECRET_TOKEN')));
    expect(json, isNot(contains('SECRET_REFRESH')));
  });

  test(
    'tiến độ của nguồn app không còn hỗ trợ bị bỏ qua, không đổ vào nguồn khác',
    () async {
      final prefs = await _freshDevice();
      final data = {
        'app': BackupService.appTag,
        'version': BackupService.formatVersion,
        'readings': const [],
        'progress': {
          'nguon-da-go': {
            'b1': {
              'c1': {'o': 500.0, 'r': 0.5, 'l': _layout, 't': 999},
            },
          },
        },
      };
      final report = await BackupService(prefs).import(data);

      expect(report.skippedSources, 1);
      expect(report.chapters, 0);
      expect(
        prefs.progress.spot(kMetruyenChuSource, bookId: 'b1', chapterId: 'c1'),
        isNull,
      );
    },
  );

  group('decode', () {
    test('từ chối file JSON của app khác', () {
      expect(
        () => BackupService.decode('{"app":"khac","version":1}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('từ chối file không phải JSON', () {
      expect(
        () => BackupService.decode('khong phai json'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('từ chối định dạng mới hơn app biết', () {
      final json = jsonEncode({
        'app': BackupService.appTag,
        'version': BackupService.formatVersion + 1,
      });
      expect(
        () => BackupService.decode(json),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });
}
