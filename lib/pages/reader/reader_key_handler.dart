import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/tokens.dart';

/// Xử lý bàn phím của trình đọc: mũi tên trái/phải lật chương, lên/xuống +
/// PageUp/PageDown cuộn. Tách khỏi state để logic phím không phình state.
class ReaderKeyHandler {
  final ScrollController scroll;
  final void Function(String?) goTo;
  final String? Function() prevId;
  final String? Function() nextId;

  ReaderKeyHandler({
    required this.scroll,
    required this.goTo,
    required this.prevId,
    required this.nextId,
  });

  /// Một nhịp cuộn của mũi tên lên/xuống — nửa khung nhìn: đủ dài để đọc nhanh
  /// mà vẫn chừa nửa màn cũ làm mốc mắt, giữ nhịp khi bấm liên tục.
  static const _arrowScrollFactor = 0.5;

  /// Nhịp cuộn của Page Up/Page Down — gần trọn một màn.
  static const _pageScrollFactor = 0.9;

  /// Trái/phải lật chương, lên/xuống + PageUp/PageDown cuộn nội dung.
  ///
  /// Lật chương chỉ nhận KeyDownEvent (giữ phím không được bắn hàng loạt
  /// chương), còn cuộn thì nhận cả KeyRepeatEvent để giữ phím là cuộn đều.
  KeyEventResult handle(FocusNode node, KeyEvent event) {
    final repeat = event is KeyRepeatEvent;
    if (event is! KeyDownEvent && !repeat) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowLeft) {
      if (!repeat) goTo(prevId());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (!repeat) goTo(nextId());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      return _scrollByViewport(-_arrowScrollFactor);
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      return _scrollByViewport(_arrowScrollFactor);
    }
    if (key == LogicalKeyboardKey.pageUp) {
      return _scrollByViewport(-_pageScrollFactor);
    }
    if (key == LogicalKeyboardKey.pageDown) {
      return _scrollByViewport(_pageScrollFactor);
    }
    return KeyEventResult.ignored;
  }

  /// Cuộn [factor] lần chiều cao khung nhìn (âm = lên). Kẹp trong biên cuộn nên
  /// bấm tiếp ở đầu/cuối chương là vô hại.
  KeyEventResult _scrollByViewport(double factor) {
    if (!scroll.hasClients) return KeyEventResult.ignored;
    final pos = scroll.position;
    final target = (pos.pixels + pos.viewportDimension * factor).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    // Đã ở sát biên -> không animate (khỏi nuốt phím một cách vô nghĩa), nhưng
    // vẫn báo handled để mũi tên không rơi xuống ScrollAction mặc định.
    if (target != pos.pixels) {
      pos.animateTo(
        target,
        duration: AppMotion.sheet,
        curve: AppMotion.enter,
      );
    }
    return KeyEventResult.handled;
  }
}
