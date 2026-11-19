import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:metruyen_moi/services/source/hedged_request.dart';

/// Nhà mạng chặn tên miền truyện theo SNI: lượt bị chặn treo tới hết timeout,
/// nhưng vài lượt lại lọt một. [hedged] bắn thêm lượt khi lượt trước treo.
void main() {
  const delays = [Duration(milliseconds: 30), Duration(milliseconds: 60)];

  /// Lượt thứ i (từ 0) chạy theo [plan]: `null` = treo mãi, chuỗi = trả về
  /// ngay, `Exception` = hỏng ngay.
  Future<String> Function() scripted(List<Object?> plan, List<int> calls) {
    return () {
      final i = calls.length;
      calls.add(i);
      final step = i < plan.length ? plan[i] : null;
      if (step == null) return Completer<String>().future; // treo
      if (step is Exception) return Future.error(step);
      return Future.value(step as String);
    };
  }

  test('lượt đầu trả lời được thì không bắn thêm lượt nào', () async {
    final calls = <int>[];
    final res = await hedged(scripted(['ok'], calls), delays: delays);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(res, 'ok');
    expect(calls, [0]);
  });

  test('lượt đầu treo -> lượt dự phòng vào được thì dùng lượt đó', () async {
    final calls = <int>[];
    final res = await hedged(scripted([null, 'ok'], calls), delays: delays);

    expect(res, 'ok');
    expect(calls, [0, 1]);
  });

  test('hai lượt đầu treo -> lượt thứ ba cứu được', () async {
    final calls = <int>[];
    final res = await hedged(
      scripted([null, null, 'ok'], calls),
      delays: delays,
    );

    expect(res, 'ok');
    expect(calls, [0, 1, 2]);
  });

  test('lượt đầu hỏng ngay -> báo lỗi luôn, không chờ lượt dự phòng', () async {
    final calls = <int>[];
    final sw = Stopwatch()..start();
    await expectLater(
      hedged(
        scripted([const SocketException('Failed host lookup')], calls),
        delays: delays,
      ),
      throwsA(isA<SocketException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(sw.elapsedMilliseconds, lessThan(30 + 100 + 50));
    expect(calls, [0], reason: 'huỷ các mốc còn lại để chuyển host ngay');
  });

  test('lượt dự phòng hỏng nhưng lượt đầu còn treo -> chờ lượt kế', () async {
    final calls = <int>[];
    final res = await hedged(
      scripted([null, const SocketException('reset'), 'ok'], calls),
      delays: delays,
    );

    expect(res, 'ok');
    expect(calls, [0, 1, 2]);
  });

  test('treo hết -> không tự kết thúc, để timeout bên ngoài quyết', () async {
    final calls = <int>[];
    await expectLater(
      hedged(
        scripted([null, null, null], calls),
        delays: delays,
      ).timeout(const Duration(milliseconds: 150)),
      throwsA(isA<TimeoutException>()),
    );
    expect(calls, [0, 1, 2]);
  });
}
