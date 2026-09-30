import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Theo dõi máy có đang ở WiFi/Ethernet không — tự tải chỉ chạy qua mạng
/// không tính cước (tránh tốn 4G).
class WifiWatcher {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  void Function()? _onRegained;
  bool _wifi = true; // giả định có tới khi kiểm tra xong

  bool get hasWifi => _wifi;

  /// Bắt đầu theo dõi; [onRegained] chạy mỗi lần mạng vừa có WiFi trở lại.
  ///
  /// Nếu plugin connectivity thiếu/lỗi (MissingPluginException...), coi như có
  /// mạng để không chặn tải, và nuốt lỗi cho khỏi spam.
  void start(void Function() onRegained) {
    _onRegained = onRegained;
    _sub ??= _connectivity.onConnectivityChanged.listen(
      _update,
      onError: (_) => _wifi = true,
    );
    _connectivity.checkConnectivity().then(_update).catchError((_) {});
  }

  void _update(List<ConnectivityResult> results) {
    final wifi =
        results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
    final regained = wifi && !_wifi;
    _wifi = wifi;
    if (regained) _onRegained?.call();
  }
}
