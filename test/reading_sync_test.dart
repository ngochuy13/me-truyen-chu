import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/models/app_user.dart';
import 'package:metruyen_moi/models/reading.dart';
import 'package:metruyen_moi/services/auth.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';
import 'package:metruyen_moi/services/reading_sync_state.dart';

import 'support/fake_backend.dart';

const _perPage = 15;
const _user = AppUser(
  id: 'uid',
  name: 'Ai đó',
  email: 'a@b.c',
  avatar: null,
  level: 1,
  rank: '',
  isPremium: false,
);

Reading _reading(int i) => Reading(
  bookId: 'b$i',
  chapterId: 'c1',
  chapterIndex: 1,
  updatedAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
  book: fakeStory('Truyện $i', id: 'b$i'),
);

/// Máy chủ có [total] bộ, chia trang [_perPage] bộ.
Future<List<Reading>> Function(int page) _shelf(int total) =>
    (page) async => [
      for (var i = (page - 1) * _perPage; i < page * _perPage && i < total; i++)
        _reading(i),
    ];

/// Tủ truyện trên máy chủ từng chỉ về ~20 bộ / 788 bộ: lỗi bị nuốt thành "hết
/// danh sách", còn trần 50 trang + kho 200 mục cắt nốt phần còn lại.
void main() {
  late Prefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await Prefs.load();
  });

  /// Đăng nhập sẵn vào nguồn giả có [onReadings], rồi khôi phục phiên — lượt
  /// kéo tủ truyện chạy nền; đợi nó xong.
  Future<AuthController> restoreWith(
    Future<List<Reading>> Function(int page) onReadings,
  ) async {
    final source = fakeSource(
      id: 'test-src',
      build: () =>
          FakeBackend(onAccount: () async => _user, onReadings: onReadings),
    );
    await prefs.saveSession(
      source,
      const Session(token: 'tok', refreshToken: '', userId: 'uid'),
    );
    final api = MeTruyenApi(
      source: source,
      localReadings: prefs.localReadings,
      syncPageGap: Duration.zero,
    );
    addTearDown(api.dispose);
    final auth = AuthController(api: api, prefs: prefs);
    final done = Completer<void>();
    void listener() {
      final p = auth.readingSync.value.phase;
      if (p == ReadingSyncPhase.done || p == ReadingSyncPhase.failed) {
        if (!done.isCompleted) done.complete();
      }
    }

    auth.readingSync.addListener(listener);
    auth.addListener(() {
      if (auth.sessionExpired && !done.isCompleted) done.complete();
    });
    await auth.restore();
    await done.future.timeout(const Duration(seconds: 10));
    return auth;
  }

  test('tủ 788 bộ (53 trang, quá trần 50 trang cũ) -> về đủ 788 bộ', () async {
    final auth = await restoreWith(_shelf(788));

    expect(auth.readingSync.value.phase, ReadingSyncPhase.done);
    expect(auth.readingSync.value.count, 788);
    expect(prefs.localReadings.all(), hasLength(788));
  });

  test('API trả lặp một trang mãi -> dừng, không lặp vô hạn', () async {
    var calls = 0;
    final auth = await restoreWith((page) async {
      calls++;
      return [for (var i = 0; i < _perPage; i++) _reading(i)];
    });

    expect(auth.readingSync.value.count, _perPage);
    expect(calls, 2, reason: 'trang 2 toàn truyện đã thấy -> dừng');
  });

  test('lỗi giữa chừng -> báo lỗi, giữ phần đã kéo về', () async {
    final auth = await restoreWith((page) async {
      if (page == 3) throw const ApiException('Máy chủ lỗi', statusCode: 500);
      return _shelf(100)(page);
    });

    final s = auth.readingSync.value;
    expect(s.phase, ReadingSyncPhase.failed);
    expect(s.count, 30);
    expect(s.message, 'Máy chủ lỗi');
    expect(prefs.localReadings.all(), hasLength(30));
    expect(auth.isLoggedIn, isTrue, reason: 'lỗi 500 không được đăng xuất');
  });

  test('401 giữa chừng -> báo phiên hết hạn thay vì im lặng', () async {
    final auth = await restoreWith((page) async {
      if (page == 2) throw const ApiException('Hết hạn', statusCode: 401);
      return _shelf(100)(page);
    });

    expect(auth.sessionExpired, isTrue);
    expect(prefs.localReadings.all(), hasLength(_perPage));
  });
}
