import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/metruyen_api.dart';

/// Smoke test luồng đăng ký/đăng nhập THẬT (Firebase REST + `/auth/verify`) qua
/// đúng code của app. Tạo một tài khoản dùng-một-lần trên backend. Cần mạng.
void main() {
  final api = MeTruyenApi();

  test('register -> verify -> account -> track reading', () async {
    final email = 'mtc_dart_${DateTime.now().millisecondsSinceEpoch}@gmail.com';
    const password = 'Test1234!';

    await api.register(email, password);
    expect(api.authToken, isNotNull, reason: 'không nhận được idToken');
    expect(api.refreshToken, isNotNull, reason: 'không nhận được refreshToken');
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
    await api.trackReading(book.id, chapter.id, chapter.index);

    // Phải thật sự xuất hiện trong "Đang đọc" — server chỉ ghi nhận khi body
    // POST có `currentChapter`, thiếu nó thì vẫn 200 mà danh sách rỗng.
    final readings = await api.fetchReadings();
    // ignore: avoid_print
    print('READINGS sau khi track: ${readings.length}');
    final tracked = readings.where((r) => r.bookId == book.id);
    expect(tracked, isNotEmpty, reason: 'truyện vừa đọc không vào "Đang đọc"');
    expect(tracked.first.chapterIndex, chapter.index);
  });

  test('sai mật khẩu -> lỗi thân thiện', () async {
    try {
      await api.login('khong_ton_tai_zzz@gmail.com', 'wrongpass');
      fail('đáng lẽ phải ném lỗi');
    } catch (e) {
      // ignore: avoid_print
      print('LOGIN FAIL (đúng như mong đợi): $e');
      expect(e.toString().toLowerCase(), contains('mật khẩu'));
    }
  });

  tearDownAll(api.dispose);
}
