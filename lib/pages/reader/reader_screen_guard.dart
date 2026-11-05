import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Quản màn hình trong lúc đọc: giữ màn không tự tắt và ẩn thanh hệ thống
/// (status bar / navigation bar) khi đọc toàn màn hình.
///
/// Gom hai thứ "đụng vào hệ điều hành" về một chỗ để trình đọc chỉ cần báo
/// trạng thái mong muốn, còn việc **trả lại nguyên trạng** khi rời trình đọc
/// ([dispose]) không bao giờ bị quên ở một nhánh nào đó.
class ReaderScreenGuard {
  bool _awake = false;
  bool _immersive = false;

  /// Thanh hệ thống chỉ có nghĩa trên điện thoại — desktop/web bỏ qua.
  static bool get _mobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Bật/tắt giữ màn hình sáng. Gọi lặp lại cùng giá trị là vô hại.
  void keepAwake(bool on) {
    if (on == _awake) return;
    _awake = on;
    unawaited(_wakelock(on));
  }

  /// Ẩn ([on] = true) hoặc hiện lại thanh hệ thống.
  void immersive(bool on) {
    if (!_mobile || on == _immersive) return;
    _immersive = on;
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ),
    );
  }

  /// Trả màn hình về như trước khi mở trình đọc.
  void dispose() {
    keepAwake(false);
    immersive(false);
  }

  /// Plugin lỗi (nền tảng không hỗ trợ, test không có channel) thì chỉ mất
  /// tính năng giữ sáng — không được làm sập trình đọc.
  static Future<void> _wakelock(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Không đổi được wakelock: $e');
    }
  }
}
