import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:metruyen_moi/services/api_types.dart';
import 'package:metruyen_moi/services/source/source_registry.dart';
import 'package:metruyen_moi/services/sources/metruyencv/metruyencv_backend.dart';

/// Tên miền của các nguồn hay bị đổi/chặn. `SourceHttp` vì vậy giữ **danh sách
/// host cùng một backend** và tự nhảy sang host kế khi host đang dùng chết —
/// người dùng không phải chờ bản phát hành mới.
void main() {
  const ok = '{"data":[]}';
  const jsonHeader = {'content-type': 'application/json'};

  /// Client giả: host nào nằm trong [dead] thì ném lỗi mạng như tên miền chết.
  MockClient clientWithDeadHosts(Set<String> dead, List<Uri> calls) =>
      MockClient((req) async {
        calls.add(req.url);
        if (dead.contains(req.url.host)) {
          throw const SocketException('Failed host lookup');
        }
        return http.Response(ok, 200, headers: jsonHeader);
      });

  group('MeTruyenCV — ba tên miền một backend', () {
    test('host chính sống thì không đụng tới host dự phòng', () async {
      final calls = <Uri>[];
      final backend = MetruyenCvBackend(
        client: clientWithDeadHosts(const {}, calls),
      );
      addTearDown(backend.dispose);

      await backend.fetchStories(filter: const StoryFilter());

      expect(calls.single.host, 'ios.lonoapp.net');
    });

    test('host chính chết -> nhảy sang host dự phòng', () async {
      final calls = <Uri>[];
      final backend = MetruyenCvBackend(
        client: clientWithDeadHosts(const {'ios.lonoapp.net'}, calls),
      );
      addTearDown(backend.dispose);

      await backend.fetchStories(filter: const StoryFilter());

      expect(calls.map((u) => u.host), [
        'ios.lonoapp.net',
        'worker.metruyencv.com',
      ]);
    });

    test('nhảy host xong thì ở lại đó, khỏi chờ host chết mỗi lần', () async {
      final calls = <Uri>[];
      final backend = MetruyenCvBackend(
        client: clientWithDeadHosts(const {'ios.lonoapp.net'}, calls),
      );
      addTearDown(backend.dispose);

      await backend.fetchStories(filter: const StoryFilter());
      calls.clear();
      await backend.fetchStories(filter: const StoryFilter());

      expect(calls.single.host, 'worker.metruyencv.com');
    });

    test('chết hết mọi host -> báo lỗi mạng, không treo', () async {
      final calls = <Uri>[];
      final backend = MetruyenCvBackend(
        client: clientWithDeadHosts(const {
          'worker.metruyencv.com',
          'backend.metruyencv.com',
          'ios.lonoapp.net',
        }, calls),
      );
      addTearDown(backend.dispose);

      await expectLater(
        backend.fetchStories(filter: const StoryFilter()),
        throwsA(isA<ApiException>()),
      );
      // Đã thử đủ cả ba, mỗi host đúng một lần.
      expect(calls.map((u) => u.host).toSet(), hasLength(3));
      expect(calls, hasLength(3));
    });

    test('query giữ nguyên khi đổi host', () async {
      final calls = <Uri>[];
      final backend = MetruyenCvBackend(
        client: clientWithDeadHosts(const {'ios.lonoapp.net'}, calls),
      );
      addTearDown(backend.dispose);

      await backend.fetchStories(filter: const StoryFilter());

      expect(calls.first.path, calls.last.path);
      expect(calls.first.queryParameters, calls.last.queryParameters);
      expect(calls.last.queryParameters['filter[state]'], 'published');
    });
  });

  test('mọi nguồn khai ít nhất một host, không trùng nhau', () {
    for (final source in SourceRegistry.all) {
      final backend = source.build();
      addTearDown(backend.dispose);
      // `baseUrls` nằm trên mixin SourceHttp, không có trong NovelBackend.
      final hosts = (backend as dynamic).baseUrls as List<String>;

      expect(hosts, isNotEmpty, reason: '${source.id} không khai host nào');
      expect(
        hosts.toSet(),
        hasLength(hosts.length),
        reason: '${source.id} khai trùng host -> thử lại đúng host vừa chết',
      );
      // ⚠️ Ngoại lệ http: rungtruyen + truyenyy — máy chủ (đứng sau Cloudflare)
      // reset luôn bắt tay TLS kể cả với SNI/browser UA hoặc BoringSSL của
      // Flutter, chỉ http trả 200. Ép https là làm hỏng nguồn này trên máy thật.
      // Mọi nguồn khác phải https.
      for (final url in hosts) {
        final isHttpOnlyLegacy = (source.id == 'rungtruyen' ||
                source.id == 'truyenyy') &&
            Uri.parse(url).isScheme('http');
        expect(
          isHttpOnlyLegacy || Uri.parse(url).isScheme('https'),
          isTrue,
          reason: '$url không phải https',
        );
      }
    }
  });
}
