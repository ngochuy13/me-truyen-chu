import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// Đã đăng nhập MeTruyenCV thì **mọi** call phải kèm token — kể cả danh sách
/// truyện, chi tiết, chương — chứ không chỉ các call bắt buộc đăng nhập
/// (`account`, `readings`). Chưa đăng nhập thì không gửi header này.
void main() {
  late List<http.Request> calls;
  late MetruyenCvBackend backend;

  const jsonHeaders = {'content-type': 'application/json'};

  MetruyenCvBackend build(String Function(http.Request req) body) =>
      MetruyenCvBackend(
        client: MockClient((req) async {
          calls.add(req);
          return http.Response(body(req), 200, headers: jsonHeaders);
        }),
      );

  /// Chi tiết truyện / nội dung chương cần `data` là object; còn lại list rỗng.
  String catalogBody(http.Request req) =>
      RegExp(r'/(books|chapters)/\d+$').hasMatch(req.url.path)
      ? '{"data":{"id":1,"name":"x"}}'
      : '{"data":[]}';

  /// Mọi call đọc công khai mà app dùng.
  Future<void> readEverything() async {
    await backend.fetchStories(filter: const StoryFilter());
    await backend.searchStories('tu tien');
    await backend.fetchRanking(type: LeaderboardType.overall);
    await backend.fetchCategories();
    await backend.fetchStoryDetail('1');
    await backend.fetchStoriesByAuthor('3167');
    await backend.fetchStoriesByUploader('1000493');
    await backend.fetchChapters('1');
    await backend.fetchChapterContent('1');
  }

  setUp(() {
    calls = [];
    backend = build(catalogBody);
  });

  tearDown(() => backend.dispose());

  test('đã đăng nhập -> mọi call đọc đều kèm Bearer token', () async {
    backend.restoreSession(token: 'tok-cv', refreshToken: '', userId: '42');

    await readEverything();

    expect(calls, hasLength(9));
    for (final req in calls) {
      expect(
        req.headers['authorization'],
        'Bearer tok-cv',
        reason: req.url.path,
      );
    }
  });

  test('chưa đăng nhập -> không call nào gửi authorization', () async {
    await readEverything();

    expect(calls, hasLength(9));
    for (final req in calls) {
      expect(
        req.headers.containsKey('authorization'),
        isFalse,
        reason: req.url.path,
      );
    }
  });

  test('vừa login xong, fetchAccount kèm token dù chưa có userId', () async {
    backend.dispose();
    backend = build(
      (req) => req.url.path.endsWith('/auth/login')
          ? '{"data":{"token":"new-tok"}}'
          : '{"data":{"user":{"id":7,"name":"A"}}}',
    );

    await backend.login('a@b.c', 'pw');
    await backend.fetchAccount();

    expect(calls.first.headers.containsKey('authorization'), isFalse);
    expect(calls.last.url.path, endsWith('/account'));
    expect(calls.last.headers['authorization'], 'Bearer new-tok');
  });
}
