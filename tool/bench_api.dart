// Bench "time response" của nguồn mặc định (metruyenchu) — đo đúng pipeline
// app đang chạy: http.Client (dart:io, keep-alive) -> body bytes ->
// json.decode -> MetruyenChuMapper (giống MetruyenChuBackend).
//
// Chạy: dart run tool/bench_api.dart [--repeats 5]
//
// Mỗi endpoint in: status, bytes, TTFB ms (lần đầu = DNS+TCP+TLS+server;
// các lần sau = server+body), thời gian parse ms (decode + mapper, median
// qua 20 vòng). Cover ảnh: bytes + thời gian tải (cold client, không
// keep-alive giữa các ảnh).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:metruyen_moi/services/sources/metruyenchu/metruyenchu_mapper.dart';

const _base = 'https://api-app.metruyenchu.co/api';
const _parseRepeats = 20;

class Probe {
  int status = 0;
  int bytes = 0;
  int ttfb = -1;
  int bodyMs = -1;
  int total = -1;
  String? error;
  dynamic data; // phần `.data` của envelope
}

Future<Probe> probe(
  HttpClient client,
  String path, [
  Map<String, dynamic>? query,
]) async {
  final p = Probe();
  final uri = Uri.parse(
    '$_base/$path',
  ).replace(queryParameters: query?.map((k, v) => MapEntry(k, v.toString())));
  final sw = Stopwatch()..start();
  try {
    final req = await client.getUrl(uri);
    req.headers.set('accept', 'application/json');
    final res = await req.close();
    p.status = res.statusCode;
    p.ttfb = sw.elapsed.inMilliseconds;
    final chunks = <List<int>>[];
    await for (final chunk in res) {
      chunks.add(chunk);
    }
    p.total = sw.elapsed.inMilliseconds;
    p.bodyMs = p.total - p.ttfb;
    p.bytes = chunks.fold<int>(0, (n, c) => n + c.length);
    if (p.status >= 200 && p.status < 300) {
      final bytes = <int>[];
      for (final c in chunks) {
        bytes.addAll(c);
      }
      final body = json.decode(utf8.decode(bytes)) as Map<String, dynamic>;
      p.data = body['data'];
    }
  } on Object catch (e) {
    p.error = '$e';
  }
  return p;
}

/// Parse đúng như backend: json.decode -> mapper. Trả median qua N vòng.
/// (Body đã có sẵn -> chỉ đo CPU, không trùng với mạng.)
List<int> benchParse(List<int> bodyBytes, dynamic Function(dynamic) map) {
  final times = <int>[];
  for (var i = 0; i < _parseRepeats; i++) {
    final sw = Stopwatch()..start();
    final decoded = json.decode(utf8.decode(bodyBytes));
    final data = decoded is Map<String, dynamic> ? decoded['data'] : decoded;
    map(data);
    times.add(sw.elapsed.inMilliseconds);
  }
  times.sort();
  return times;
}

Future<Probe> probeRaw(HttpClient client, String url, List<int>? sink) async {
  final p = Probe();
  final sw = Stopwatch()..start();
  try {
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close();
    p.status = res.statusCode;
    final chunks = <List<int>>[];
    await for (final chunk in res) {
      chunks.add(chunk);
    }
    p.total = sw.elapsed.inMilliseconds;
    p.bytes = chunks.fold<int>(0, (n, c) => n + c.length);
    for (final c in chunks) {
      sink?.addAll(c);
    }
  } on Object catch (e) {
    p.error = '$e';
  }
  return p;
}

Future<void> main(List<String> args) async {
  final repeatsArg = args.indexOf('--repeats');
  final repeats = repeatsArg > 0 ? int.parse(args[repeatsArg + 1]) : 5;
  final mapper = const MetruyenChuMapper();

  // --- Warmup (DNS/TLS handshake đầu, kết nối chết...) ---
  final warm = HttpClient();
  await probe(warm, 'book/latest', {'limit': 1, 'page': 1});
  warm.close(force: true);

  // --- Round-trip: cold (DNS+TCP+TLS) ---
  final cold = HttpClient();
  final coldProbe = await probe(cold, 'book/latest', {'limit': 20, 'page': 1});
  cold.close(force: true);

  // --- Steady-state (keep-alive) cho từng endpoint ---
  final client = HttpClient();
  final results = <String, List<Probe>>{};

  Future<List<Probe>> times(String path, Map<String, dynamic>? q) async {
    final list = <Probe>[];
    for (var i = 0; i < repeats; i++) {
      list.add(await probe(client, path, q));
    }
    results[path] = list;
    return list;
  }

  final feed = await times('book/latest', {'limit': 20, 'page': 1});
  if (feed.first.status != 200) {
    stderr.writeln('FEED FAILED: ${feed.first.error ?? feed.first.status}');
    exit(1);
  }

  final firstBook = (feed.first.data as List).first;
  final bookId = (firstBook as Map)['_id']?.toString() ?? '';
  final bookSlug = firstBook['slug']?.toString() ?? '';

  await times('category', null);
  await times('book/id/$bookId', null);
  await times('chapter', {'bookId': bookId, 'limit': 20, 'page': 1});
  await times('chapter/select-list', {'bookId': bookId});

  // --- Cover: 6 ảnh đầu (hero + dòng đầu) ---
  final covers = <String>[];
  for (final item in (feed.first.data as List).take(6)) {
    final poster = (item as Map)['poster'] as Map?;
    final url = (poster?['cover'] ?? poster?['list'])?.toString();
    if (url != null && url.isNotEmpty) covers.add(url);
  }
  final coverProbeClient = HttpClient();
  final coverTimes = <int>[];
  for (final url in covers) {
    final p = await probeRaw(coverProbeClient, url, null);
    coverTimes.add(p.total);
  }
  coverProbeClient.close(force: true);

  client.close(force: true);

  // --- In báo cáo ---
  String stat(List<int> xs) => xs.isEmpty
      ? '-'
      : '${xs.reduce((a, b) => a < b ? a : b)} / '
            '${xs[xs.length ~/ 2]} / ${xs.reduce((a, b) => a > b ? a : b)}'
            ' (min/med/max)';

  stdout.writeln(
    '=== ROUND TRIP (ms) — cold = +DNS+TCP+TLS, steady = keep-alive ===',
  );
  stdout.writeln(
    'book/latest cold : ${coldProbe.status} ${coldProbe.bytes}B '
    'ttfb=${coldProbe.ttfb} body=${coldProbe.bodyMs} total=${coldProbe.total}',
  );
  for (final entry in results.entries) {
    final xs = entry.value.map((p) => p.total).toList();
    final p0 = entry.value.first;
    stdout.writeln(
      '${entry.key.padRight(28)}: ${p0.status} ${p0.bytes.toString().padLeft(6)}B'
      '  ttfb ${stat(entry.value.map((p) => p.ttfb).toList())}'
      '  total ${stat(xs)}',
    );
  }

  stdout.writeln('');
  stdout.writeln(
    '=== PARSE (ms) — json.decode + mapper, $_parseRepeats vòng ===',
  );
  // body bytes của feed — lưu lại từ probe đầu của mỗi endpoint không đủ,
  // gọi lại 1 lần để có body (rẻ, client đã đóng -> mở mới).
  final parseClient = HttpClient();
  Future<List<int>> bodyOf(String path, Map<String, dynamic>? q) async {
    final uri = Uri.parse(
      '$_base/$path',
    ).replace(queryParameters: q?.map((k, v) => MapEntry(k, v.toString())));
    final req = await parseClient.getUrl(uri);
    req.headers.set('accept', 'application/json');
    final res = await req.close();
    final chunks = <int>[];
    await for (final c in res) {
      chunks.addAll(c);
    }
    return chunks;
  }

  final feedBytes = await bodyOf('book/latest', {'limit': 20, 'page': 1});
  final detailBytes = await bodyOf('book/id/$bookId', null);
  final chapBytes = await bodyOf('chapter', {
    'bookId': bookId,
    'limit': 20,
    'page': 1,
  });
  final navBytes = await bodyOf('chapter/select-list', {'bookId': bookId});
  parseClient.close(force: true);

  stdout.writeln(
    'feed list  (20 truyện) : ${stat(benchParse(feedBytes, mapper.stories))}',
  );
  stdout.writeln(
    'detail     (1 truyện)  : ${stat(benchParse(detailBytes, (d) => mapper.story(d as Map<String, dynamic>)))}',
  );
  stdout.writeln(
    'chapters   (20 chương)  : ${stat(benchParse(chapBytes, mapper.chapters))}',
  );
  stdout.writeln(
    'select-list (mục lục)   : ${stat(benchParse(navBytes, mapper.chapterNavs))}',
  );

  stdout.writeln('');
  stdout.writeln('=== COVERS (ms) — 6 bìa, tải tuần tự, cold-ish ===');
  stdout.writeln(
    'sizes: ${covers.map((i) => (i.split('/').last).substring(0, math.min(12, i.split('/').last.length))).join(' ')}',
  );
  stdout.writeln(
    'times: ${coverTimes.join(', ')}  median=${coverTimes.isNotEmpty ? coverTimes[coverTimes.length ~/ 2] : -1}',
  );
  stdout.writeln('book: $bookId ($bookSlug)');
}
