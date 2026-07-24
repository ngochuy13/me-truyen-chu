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

  final ScrollController controller;
  final ReadingProgressStore store;
  final NovelSource source;
  final String bookId;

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
    // Bật ngay từ đây: lúc danh sách mới gắn vào, vị trí nhảy về 0 cũng bắn ra
    // sự kiện cuộn — ăn phải là ghi đè mất chỗ đọc dở vừa đọc lên.
    _restoring = true;
    try {
      final spot = store.spot(source, bookId: bookId, chapterId: chapterId);
      if (spot == null) return;

      await WidgetsBinding.instance.endOfFrame;
      if (!_alive) return;

      // Cùng bố cục -> offset pixel cũ trỏ đúng đoạn văn cũ. Khác bố cục (đổi
      // cỡ chữ, xoay máy) -> chữ ngắt dòng khác đi, chỉ còn tỉ lệ để áng chừng.
      if (spot.fits(_layout)) {
        await _jumpExact(spot.offset);
        return;
      }
      await _jumpApprox(spot.ratio);
    } finally {
      _restoring = false;
    }
  }

  bool get _alive => !_disposed && controller.hasClients;

  /// Nhảy thẳng tới offset cũ — chính xác ngay cả khi danh sách chưa dựng tới
  /// đó. Nhịp thứ hai chỉ để chỉnh lại nếu chương đã ngắn đi và vị trí cũ bị
  /// kéo về cuối.
  Future<void> _jumpExact(double offset) async {
    if (offset <= 0) return;
    controller.jumpTo(offset);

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
    if (ratio <= 0) return;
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
  }

  void _onScroll() {
    if (_restoring || _disposed || !controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) return;

    _offset = position.pixels;
    _ratio = (position.pixels / position.maxScrollExtent).clamp(0, 1);
    _dirty = true;
    _saveTimer ??= Timer(_saveEvery, () {
      _saveTimer = null;
      _save();
    });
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
