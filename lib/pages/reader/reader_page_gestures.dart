part of '../reader_page.dart';

/// Chạm màn hình của trình đọc: lật trang bằng mép, ẩn/hiện thanh công cụ,
/// nhường tay người dùng khi đang tự cuộn.
extension _ReaderPageGestures on _ReaderPageState {
  /// Chạm màn hình (chỉ nhận **chạm** cảm ứng — chuột/bàn phím trên desktop
  /// giữ nguyên giao diện):
  /// - tắt "chạm mép để lật trang": chạm đâu cũng chỉ ẩn/hiện thanh công cụ.
  ///   Đã **bỏ** chạm mép để *đổi chương* (lỡ đụng là nhảy chương, dễ ức chế).
  /// - bật: mép phải/trái lật xuống/lên **một màn trong chương**, giữa ẩn/hiện.
  void _handleTapUp(TapUpDetails details) {
    if (details.kind != PointerDeviceKind.touch) return;
    if (!_settings.tapToPage) return _toggleChrome();
    final width = MediaQuery.sizeOf(context).width;
    final x = details.globalPosition.dx / width;
    if (x < _tapEdge) return _pageBy(-1);
    if (x > 1 - _tapEdge) return _pageBy(1);
    _toggleChrome();
  }

  /// Bề ngang (tỉ lệ màn) của mỗi vùng chạm lật trang ở hai mép.
  static const _tapEdge = 0.3;

  /// Lật một màn: cuộn trọn phần chữ nhìn thấy, chừa lại một dòng làm mốc mắt.
  void _pageBy(int direction) {
    if (!_scroll.hasClients) return;
    if (_chromeVisible) _setChrome(false);
    final pad = MediaQuery.viewPaddingOf(context);
    final line = _settings.fontSize * _settings.lineHeight;
    final step =
        _scroll.position.viewportDimension - _statusInset - pad.bottom - line;
    animateScrollBy(_scroll, direction * math.max(step, line));
  }

  void _onPointerDown(PointerDownEvent _) {
    if (_auto.active) _auto.hold();
  }

  void _onPointerUp(PointerEvent _) {
    if (_auto.active) _auto.release();
  }
}
