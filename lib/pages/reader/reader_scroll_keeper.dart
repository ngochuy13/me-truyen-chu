import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/reading_progress.dart';
import '../../services/source/novel_source.dart';

/// Nhớ chỗ đang đọc trong chương: ghi lại lúc người dùng cuộn, và đưa về đúng
/// chỗ đó khi mở lại chương.
///
/// Nhảy tới một offset pixel trong `ListView.builder` là chính xác kể cả khi
/// danh sách chưa dựng tới đó, nên chỉ cần một nhịp là về đúng chỗ. Nhịp thứ
/// hai chỉ để chỉnh lại nếu chương đã ngắn đi và vị trí cũ bị kéo về cuối.
class ReaderScrollKeeper {
  ReaderScrollKeeper({
    required this.controller,
    required this.store,
    required this.source,
    required this.bookId,
  }) {
    controller.addListener(_onScroll);
  }

  /// Đang cuộn thì ghi nhiều nhất một lần mỗi nhịp này.
  static const _saveEvery = Duration(milliseconds: 500);

  /// Lệch dưới ngưỡng này coi như đã tới nơi.
  static const _tolerancePx = 1.0;

  /// Số nhịp nhắm lại khi chỉ còn áng chừng theo tỉ lệ.
  static const _approxPasses = 4;

  /// Tỉ lệ đổi ít hơn ngần này thì không báo ra — đỡ vẽ lại số % mỗi khung cuộn.
  static const _ratioStep = 0.005;

  final ScrollController controller;
  final ReadingProgressStore store;
  final NovelSource source;
  final String bookId;

  /// Tỉ lệ đã cuộn trong chương (0..1), cho nơi gọi vẽ số %. Phát ở đây thay vì
  /// gắn thêm một listener nữa vào cùng `ScrollController` để tính lại đúng
  /// phép chia mà [_onScroll] đã làm.
  final ValueNotifier<double> ratio = ValueNotifier(0);

  String? _chapterId;
  double _offset = 0;
  double _ratio = 0;
  String _layout = '';
  bool _dirty = false;
  bool _restoring = false;
  bool _disposed = false;
  Timer? _saveTimer;

  /// Chữ ký bố cục hiện tại — gọi trong `build` để chỗ đọc luôn được ghi kèm
  /// đúng cỡ chữ / font / bề ngang đang hiển thị.
  void useLayout(String layout) => _layout = layout;

  /// Cuộn về chỗ đọc dở của [chapterId]. Gọi sau khi nội dung chương đã được
  /// đưa vào cây widget — và **đừng `await`**: hàm này chờ khung hình, mà
  /// khung hình chỉ dựng được khi nơi gọi đã nhả luồng.
  Future<void> restore(String chapterId) async {
    _chapterId = chapterId;
    _dirty = false;
    ratio.value = 0; // chương mới -> % về 0 trước khi biết chỗ đọc dở
    // Bật ngay từ đây: lúc danh sách mới gắn vào, vị trí nhảy về 0 cũng bắn ra
    // sự kiện cuộn — ăn phải là ghi đè mất chỗ đọc dở vừa đọc lên.
    _restoring = true;
    try {
      final spot = store.spot(source, bookId: bookId, chapterId: chapterId);

      await WidgetsBinding.instance.endOfFrame;
      if (!_alive) return;

      // Chương chưa đọc vẫn phải tự đưa về đầu: `ScrollController` nhớ lại vị
      // trí cũ qua `PageStorage`, nên bỏ mặc thì chương mới mở ra ngay giữa
      // bài — đúng chỗ đang đọc dở của chương vừa rời.
      if (spot == null) {
        controller.jumpTo(0);
        return;
      }
      // Cùng bố cục -> offset pixel cũ trỏ đúng đoạn văn cũ. Khác bố cục (đổi
      // cỡ chữ, xoay máy) -> chữ ngắt dòng khác đi, chỉ còn tỉ lệ để áng chừng.
      if (spot.fits(_layout)) {
        await _jumpExact(spot.offset);
        return;
      }
      await _jumpApprox(spot.ratio);
    } finally {
      _restoring = false;
      // Nhảy bằng `jumpTo` có bắn sự kiện cuộn, nhưng [_onScroll] đang bị chặn
      // bởi `_restoring` -> tự đọc lại vị trí để số % không kẹt ở 0.
      _publishRatio();
    }
  }

  bool get _alive => !_disposed && controller.hasClients;

  /// Chỗ đang đứng ngay lúc này, kèm bố cục hiện tại — để đặt dấu trang.
  /// `null` khi danh sách chưa gắn hoặc chưa đo xong.
  ReadingSpot? get currentSpot {
    if (!_alive) return null;
    final position = controller.position;
    if (!position.hasContentDimensions) return null;
    final max = position.maxScrollExtent;
    return ReadingSpot(
      offset: position.pixels,
      ratio: max <= 0 ? 0 : (position.pixels / max).clamp(0.0, 1.0),
      layout: _layout,
    );
  }

  /// Nhảy thẳng tới offset cũ — chính xác ngay cả khi danh sách chưa dựng tới
  /// đó. Nhịp thứ hai chỉ để chỉnh lại nếu chương đã ngắn đi và vị trí cũ bị
  /// kéo về cuối.
  Future<void> _jumpExact(double offset) async {
    controller.jumpTo(offset < 0 ? 0 : offset);

    await WidgetsBinding.instance.endOfFrame;
    if (!_alive) return;
    final position = controller.position;
    if ((position.pixels - offset).abs() <= _tolerancePx) return;
    controller.jumpTo(offset.clamp(0, position.maxScrollExtent));
  }

  /// Áng chừng theo tỉ lệ. `maxScrollExtent` của danh sách dựng lười chỉ là
  /// ước lượng: mỗi nhịp danh sách dựng thêm thì ước lượng sát hơn, nhưng nó
  /// dao động quanh chỗ đúng chứ không bao giờ đứng hẳn — nhắm vài nhịp cho
  /// gần rồi dừng, đứng nhắm mãi chỉ tổ giật màn hình.
  Future<void> _jumpApprox(double ratio) async {
    for (var pass = 0; pass < _approxPasses; pass++) {
      final position = controller.position;
      final target = ratio * position.maxScrollExtent;
      if ((target - position.pixels).abs() <= _tolerancePx) return;
      controller.jumpTo(target);

      await WidgetsBinding.instance.endOfFrame;
      if (!_alive) return;
    }
  }

  /// Ghi ngay tiến độ đang treo — gọi trước khi đổi chương hoặc rời trình đọc.
  void flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    _save();
  }

  void dispose() {
    _disposed = true;
    flush();
    controller.removeListener(_onScroll);
    ratio.dispose();
  }

  void _onScroll() {
    if (_restoring || _disposed || !controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) return;

    _offset = position.pixels;
    _ratio = (position.pixels / position.maxScrollExtent).clamp(0, 1);
    _emitRatio(_ratio);
    _dirty = true;
    _saveTimer ??= Timer(_saveEvery, () {
      _saveTimer = null;
      _save();
    });
  }

  /// Đọc lại tỉ lệ từ vị trí cuộn hiện tại rồi báo ra — dùng khi vị trí đổi mà
  /// không đi qua [_onScroll]. Chương ngắn hơn một màn hình coi như đã đọc hết.
  void _publishRatio() {
    if (!_alive) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    if (position.maxScrollExtent <= 0) {
      ratio.value = 0;
      return;
    }
    _emitRatio((position.pixels / position.maxScrollExtent).clamp(0.0, 1.0));
  }

  /// Bỏ qua thay đổi vụn, nhưng hai đầu mút (0 và 1) thì luôn báo cho đúng.
  void _emitRatio(double value) {
    final settled = value <= 0 || value >= 1;
    if (!settled && (value - ratio.value).abs() < _ratioStep) return;
    ratio.value = value;
  }

  void _save() {
    final chapterId = _chapterId;
    // Chương chỉ mở ra xem rồi thoát thì không cần ghi gì.
    if (!_dirty || chapterId == null) return;
    _dirty = false;
    unawaited(
      store.save(
        source,
        bookId: bookId,
        chapterId: chapterId,
        spot: ReadingSpot(offset: _offset, ratio: _ratio, layout: _layout),
      ),
    );
  }
}
