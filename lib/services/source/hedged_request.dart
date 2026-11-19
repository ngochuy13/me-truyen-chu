import 'dart:async';

/// Mốc gửi thêm lượt dự phòng khi lượt trước vẫn chưa trả lời. Response bình
/// thường về trong < 1s, nên 3s im lặng gần như chắc là kết nối đang treo.
const List<Duration> kHedgeDelays = [
  Duration(seconds: 3),
  Duration(seconds: 6),
];

/// Gọi [attempt], và nếu tới mỗi mốc trong [delays] vẫn chưa có kết quả thì gửi
/// thêm một lượt song song — lượt nào về trước thì dùng lượt đó.
///
/// Vì sao: nhà mạng chặn một số tên miền truyện theo SNI — TCP nối được, gửi
/// ClientHello xong thì treo tới hết timeout, nhưng cứ vài lượt lại lọt một
/// lượt. Đợi trọn một timeout rồi mới báo lỗi thì nguồn coi như chết; bắn thêm
/// lượt mới (kết nối mới) thì thường có lượt vào được trong vài giây.
///
/// Lượt hỏng **ngay** (DNS, từ chối kết nối) không phải kiểu treo đó: khi mọi
/// lượt đã gửi đều hỏng thì báo lỗi luôn, huỷ các mốc còn lại — để
/// `SourceHttp` chuyển sang host dự phòng không chậm hơn trước.
///
/// Chỉ dùng cho request gọi lại vô hại (GET). Không tự đặt timeout — người gọi
/// bọc `.timeout(...)` bên ngoài; các lượt còn treo bị bỏ mặc, kết quả muộn bị
/// lờ đi.
Future<T> hedged<T>(
  Future<T> Function() attempt, {
  List<Duration> delays = kHedgeDelays,
}) {
  final result = Completer<T>();
  final timers = <Timer>[];
  var launched = 0;
  var failed = 0;

  void stopTimers() {
    for (final t in timers) {
      t.cancel();
    }
  }

  void launch() {
    if (result.isCompleted) return;
    launched++;
    attempt().then(
      (value) {
        if (result.isCompleted) return;
        stopTimers();
        result.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        failed++;
        if (result.isCompleted || failed < launched) return;
        stopTimers();
        result.completeError(error, stack);
      },
    );
  }

  launch();
  for (final delay in delays) {
    timers.add(Timer(delay, launch));
  }
  return result.future;
}
