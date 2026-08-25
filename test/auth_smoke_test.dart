import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:metruyen_moi/services/metruyen_api.dart';
import 'package:metruyen_moi/services/prefs.dart';

/// Smoke test luồng đăng ký/đăng nhập THẬT (Firebase REST + `/auth/verify`) qua
/// đúng code của app. Tạo một tài khoản dùng-một-lần trên backend. Cần mạng.
void main() {
  test(
    'register -> verify -> account -> track reading -> "Đang đọc" cục bộ',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await Prefs.load();
      final api = MeTruyenApi(localReadings: prefs.localReadings);
      addTearDown(api.dispose);

      final email =
          'mtc_dart_${DateTime.now().millisecondsSinceEpoch}@gmail.com';
      const password = 'Test1234!';

      await api.register(email, password);
      expect(api.authToken, isNotNull, reason: 'không nhận được idToken');
      expect(
        api.refreshToken,
        isNotNull,
        reason: 'không nhận được refreshToken',
      );
      expect(api.isAuthenticated, isTrue);

      final user = await api.fetchAccount();
      expect(user.email, email);
      // ignore: avoid_print
      print('ACCOUNT: ${user.email} | id=${user.id} | vip=${user.isPremium}');

      // Lấy 1 truyện + chương thật để ghi nhận tiến độ đọc.
      final stories = await api.fetchStories(filter: const StoryFilter());
      final book = stories.firstWhere((s) => s.latestIndex > 0);
      final chapters = await api.fetchChapters(book.id);
      final chapter = chapters.first;
      await api.recordReading(book, chapter.id, chapter.index);

      // "Đang đọc" giờ đọc từ kho cục bộ chung — truyện vừa đọc phải có mặt,
      // bất kể có đăng nhập hay không.
      final readings = await api.fetchReadings();
      // ignore: avoid_print
      print('READINGS sau khi track: ${readings.length}');
      final tracked = readings.where((r) => r.bookId == book.id);
      expect(
        tracked,
        isNotEmpty,
        reason: 'truyện vừa đọc không vào "Đang đọc"',
      );
      expect(tracked.first.chapterIndex, chapter.index);
    },
  );

  test('sai mật khẩu -> lỗi thân thiện', () async {
    final api = MeTruyenApi();
    addTearDown(api.dispose);
    try {
      await api.login('khong_ton_tai_zzz@gmail.com', 'wrongpass');
      fail('đáng lẽ phải ném lỗi');
    } catch (e) {
      // ignore: avoid_print
      print('LOGIN FAIL (đúng như mong đợi): $e');
      expect(e.toString().toLowerCase(), contains('mật khẩu'));
    }
  });
}
